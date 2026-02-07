// Particle Synthesis Engine in Odin
//
// Description :
// This allows you to generate granular soundscapes in Odin in a very simple way.
// New compositions can be made in the compositions.odin file.
//
// 16 Waveforms :
//     Sine
//     Triangle
//     Saw
//     Square
//     Noise
//     Sine_Fold
//     Pulse
//     Supersaw ( 7 detuned saws )
//     Formant ( vocal resonances )
//     Crackle ( chaotic )
//     Chirp ( frequency sweep )
//     Harmonic_Series ( 8 partials )
//     Phase_Dist ( warped phase )
//     Soft_Clip ( overdriven )
//     Organ ( drawbar )
//     Metallic ( ring mod )
//
//
// 22 Particle Types :
//     Drone
//     Shimmer
//     Bass
//     Resonant
//     Dust
//     Bell
//     Pad
//     Choir
//     Rain
//     Thunder
//     Wind
//     Crystal
//     Whale
//     Glitch
//     Meteor
//     Swarm
//     Ocean
//     Pulse_Engine
//     Ethereal
//     Magma
//     Aurora
//     Fracture
//
//
//  Other featuresd :
//     dual oscillators
//     5 filter modes
//     pitch envelopes
//     tremolo
//     ping-pong
//     delay
//     4 musical scales ( pentatonic minor, dorian, whole-tone, harmonic series )
//     3D particle physics
//     global fade in / out
//
//

package particle_synthesis_engine

import "core:fmt"
import "core:math"
import "core:math/rand"
import "core:slice"
import "core:os"

TAU           :: 2.0 * math.PI
TOTAL_SAMPLES :: int( SAMPLE_RATE * DURATION_SEC )

//
// Granular synthesis events
//

Spawn_Event :: struct {

	time : f64,
    kind : Particle_Kind,
}

//
//  Waveform Types - 16 distinct oscillator shapes
//

Waveform :: enum {

    Sine,
    Triangle,
    Saw,
    Square,
    Noise,
    Sine_Fold,
    Pulse,
    Supersaw,
    Formant,
    Crackle,
    Chirp,
    Harmonic_Series,
    Phase_Dist,
    Soft_Clip,
    Organ,
    Metallic,
}

//
//  Particle Types - 22 unique voice characters
//

Particle_Kind :: enum {

    Drone,
    Shimmer,
    Bass,
    Resonant,
    Dust,
    Bell,
    Pad,
    Choir,
    Rain,
    Thunder,
    Wind,
    Crystal,
    Whale,
    Glitch,
    Meteor,
    Swarm,
    Ocean,
    Pulse_Engine,
    Ethereal,
    Magma,
    Aurora,
    Fracture,
}

//
//  Particule struct
//

Particle :: struct {

    alive         : bool,
    kind          : Particle_Kind,
    waveform      : Waveform,

    // Spatial
    x             : f64,
    y             : f64,
    z             : f64,
    vx            : f64,
    vy            : f64,
    vz            : f64,

    // Audio core
    freq          : f64,
    amp           : f64,
    pan           : f64,
    phase         : f64,

    // FM synthesis
    phase_mod     : f64,
    mod_freq      : f64,
    mod_phase     : f64,

    // Second oscillator for layering
    freq2         : f64,
    phase2        : f64,
    amp2          : f64,
    waveform2     : Waveform,

    // Filter state ( 2-pole SVF )
    filter_cutoff : f64,
    filter_res    : f64,
    filter_lp     : f64,
    filter_bp     : f64,
    filter_hp     : f64,

    // Second filter for serial filtering
    f2_cutoff     : f64,
    f2_res        : f64,
    f2_lp         : f64,
    f2_bp         : f64,
    f2_hp         : f64,
    use_filter2   : bool,

    // Envelope
    lifetime      : f64,
    age           : f64,
    attack        : f64,
    decay         : f64,
    sustain_level : f64,
    release       : f64,

    // Grain
    grain_size    : f64,
    grain_phase   : f64,
    use_grain     : bool,

    // Modulation
    detune        : f64,
    vibrato_rate  : f64,
    vibrato_depth : f64,
    tremolo_rate  : f64,
    tremolo_depth : f64,

    // Pitch envelope
    pitch_start   : f64,
    pitch_end     : f64,
    use_pitch_env : bool,

    // Crackle state
    crackle_state : f64,

    // Filter mode
    filter_mode   : Filter_Mode,
}

Filter_Mode :: enum {

    Lowpass,
    Bandpass,
    Highpass,
    Notch,
    Peak,
}

//
//  Delay line
//

DELAY_SIZE :: 88200   // 2 seconds in samples at 44100 Sample Rate

Delay_Line :: struct {

    buffer    : [ DELAY_SIZE ]f64,
    write_pos : int,
}

delay_write :: proc ( d      : ^Delay_Line,
	                  sample : f64 ) {

    d.buffer[ d.write_pos ] = sample
    d.write_pos = ( d.write_pos + 1 ) % DELAY_SIZE
}

delay_read :: proc ( d             : ^Delay_Line,
	                 delay_samples : int ) ->
                     f64 {

    pos := ( d.write_pos - delay_samples + DELAY_SIZE ) % DELAY_SIZE
    return d.buffer[pos]
}

//
//  Allpass and Comb filters
//

Allpass :: struct {

    delay : Delay_Line,
    size  : int,
    gain  : f64,
}

allpass_process :: proc ( a     : ^Allpass,
	                      input : f64 ) ->
                          f64 {

    delayed := delay_read( & a.delay, a.size )
    output  := -a.gain * input + delayed
    delay_write( & a.delay, input + a.gain * delayed )
    return output
}

Comb :: struct {

    delay     : Delay_Line,
    size      : int,
    feedback  : f64,
    damp      : f64,
    damp_prev : f64,
}

comb_process :: proc ( c     : ^Comb,
	                   input : f64 ) ->
                       f64 {

    output := delay_read( & c.delay, c.size )
    c.damp_prev = output * ( 1.0 - c.damp ) + c.damp_prev * c.damp
    delay_write( & c.delay, input + c.damp_prev * c.feedback )
    return output
}

//
//  Reverb - Schroeder / Freeverb style
//

NUM_COMBS   :: 8
NUM_ALLPASS :: 4

Reverb :: struct {

    combs_l   : [ NUM_COMBS ]Comb,
    combs_r   : [ NUM_COMBS ]Comb,
    allpass_l : [ NUM_ALLPASS ]Allpass,
    allpass_r : [ NUM_ALLPASS ]Allpass,
    wet       :  f64,
    dry       :  f64,
}

reverb_init :: proc ( r   : ^Reverb,
	                  wet : f64 = 0.35,
					  dry : f64 = 0.65 ) {

    cl := [ NUM_COMBS ]int{ 1557, 1617, 1491, 1422, 1277, 1356, 1188, 1116 }
    cr := [ NUM_COMBS ]int{ 1617, 1557, 1422, 1491, 1356, 1277, 1116, 1188 }
    al := [ NUM_ALLPASS ]int{ 225, 556, 441, 341 }
    ar := [ NUM_ALLPASS ]int{ 256, 579, 464, 364 }

    scale :: 3

    for i in 0 ..< NUM_COMBS {

        r.combs_l[ i ] = { size = cl[ i ] * scale, feedback = 0.86, damp = 0.25 }
        r.combs_r[ i ] = { size = cr[ i ] * scale, feedback = 0.86, damp = 0.25 }
    }

    for i in 0 ..< NUM_ALLPASS {

        r.allpass_l[ i ] = { size = al[ i ], gain = 0.5 }
        r.allpass_r[ i ] = { size = ar[ i ], gain = 0.5 }
    }

    r.wet = wet
    r.dry = dry
}

reverb_process :: proc ( r    : ^Reverb,
	                     in_l : f64,
						 in_r : f64 ) ->
                       ( f64,
                         f64 ) {

    mono := ( in_l + in_r ) * 0.5
    out_l : f64
    out_r : f64

    for i in 0 ..< NUM_COMBS {

        out_l += comb_process( & r.combs_l[ i ], mono )
        out_r += comb_process( & r.combs_r[ i ], mono )
    }
    out_l /= f64( NUM_COMBS )
    out_r /= f64( NUM_COMBS )
    for i in 0 ..< NUM_ALLPASS {

        out_l = allpass_process( & r.allpass_l[ i ], out_l )
        out_r = allpass_process( & r.allpass_r[ i ], out_r )
    }

    return in_l * r.dry + out_l * r.wet, in_r * r.dry + out_r * r.wet
}

//
//  Stereo Ping-Pong delay
//

Ping_Pong :: struct {

    delay_l  : Delay_Line,
    delay_r  : Delay_Line,
    time_l   : int,
    time_r   : int,
    feedback : f64,
    wet      : f64,
}

pingpong_init :: proc ( pp : ^Ping_Pong ) {

    pp.time_l   = int( 0.375 * f64( SAMPLE_RATE ) ) // dotted eighth
    pp.time_r   = int( 0.5 * f64( SAMPLE_RATE ) )   // quarter note
    pp.feedback = 0.35
    pp.wet      = 0.15
}

pingpong_process :: proc ( pp : ^Ping_Pong,
	                       in_l : f64,
						   in_r : f64 ) ->
                         ( f64,
                           f64 ) {

    dl := delay_read( & pp.delay_l, pp.time_l )
    dr := delay_read( & pp.delay_r, pp.time_r )
    delay_write( & pp.delay_l, in_l + dr * pp.feedback )
    delay_write( & pp.delay_r, in_r + dl * pp.feedback )
    return in_l + dl * pp.wet, in_r + dr * pp.wet
}

//
//  Oscillator - 16 waveform types
//

oscillator :: proc ( waveform : Waveform,
	                 phase    : f64,
					#any_int extra_seed : int = 0 ) ->
                    f64 {

    p := phase - math.floor( phase )

    switch waveform {

    case .Sine:
        return math.sin( TAU * p )

    case .Triangle:
        return 4.0 * abs( p - 0.5 ) - 1.0

    case .Saw:
        return 2.0 * p - 1.0

    case .Square:
        return p < 0.5 ? 1.0 : -1.0

    case .Noise:
        return rand.float64_range( -1, 1 )

    case .Sine_Fold:
        return math.sin( math.sin( TAU * p ) * 3.0 )

    case .Pulse:
        return p < 0.1 ? 1.0 : -0.1111

    case .Supersaw:
        // 7 detuned saws blended
        sum: f64 = 0
        for i in -3..=3 {

            detune := f64( i ) * 0.006
            sp     := ( p + detune ) - math.floor( p + detune )
            sum    += 2.0 * sp - 1.0
        }
        return sum / 7.0

    case .Formant:
        // Vocal formant approximation ( 3 resonant peaks )
        f1 := math.sin( TAU * p ) * math.exp( -4.0 * p )
        f2 := math.sin( TAU * p * 2.7) * math.exp( -6.0 * p ) * 0.7
        f3 := math.sin( TAU * p * 4.2) * math.exp( -8.0 * p ) * 0.4
        return f1 + f2 + f3

    case .Crackle:
        // Chaotic crackle : Lorenz-inspired
        return math.sin( TAU * p * 13.0 ) * math.cos( TAU * p * 7.0 )

    case .Chirp:
        // Frequency sweeps up within each cycle
        return math.sin( TAU * p * p * 4.0 )

    case .Harmonic_Series:
        // First 8 harmonics with 1/n falloff
        sum : f64 = 0
        for n in 1 ..= 8 {

            sum += math.sin( TAU * p * f64( n ) ) / f64( n )
        }
        return sum * 0.5

    case .Phase_Dist:
        // Phase distortion : warp the phase
        warped := p < 0.5 ? p * p * 2.0 : 1.0 - ( 1.0 - p ) * ( 1.0 - p ) * 2.0
        return math.sin( TAU * warped )

    case .Soft_Clip:
        // Overdriven sine
        return math.tanh( math.sin( TAU * p ) * 4.0 )

    case .Organ:
        // Drawbar organ : fundamental + 3rd + 5th harmonics
        return ( math.sin( TAU * p ) * 0.5 +
                 math.sin( TAU * p * 2.0 ) * 0.3 +
                 math.sin( TAU * p * 3.0 ) * 0.15 +
                 math.sin( TAU * p * 4.0 ) * 0.05 )

    case .Metallic:
        // Ring-mod style : two non-harmonic frequencies beating
        return math.sin( TAU * p ) * math.sin( TAU * p * 1.618 )

    }

    return 0.0
}

//
//  Envelope - ADSR
//

envelope :: proc ( p : ^Particle ) ->
                   f64 {

    t := p.age
    if t < 0 do return 0
    if t > p.lifetime do return 0

    if t < p.attack {

        // Exponential attack curve for smoother onset
        r := t / p.attack
        return r * r
    }
    t -= p.attack

    if t < p.decay {

    	return 1.0 + ( p.sustain_level - 1.0 ) * ( t / p.decay )
    }
    t -= p.decay

    sustain_dur := p.lifetime - p.attack - p.decay - p.release
    if sustain_dur < 0 do sustain_dur = 0
    if t < sustain_dur do return p.sustain_level
    t -= sustain_dur

    if p.release > 0 {

        r := 1.0 - ( t / p.release )
        // Exponential release for natural decay
        return p.sustain_level * max( r * r, 0 )
    }
    return 0
}

//
// Grain envelope - Hann window
//

grain_envelope :: proc ( phase : f64 ) ->
                         f64 {

    return 0.5 * ( 1.0 - math.cos( TAU * phase ) )
}

//
// State Variable Filter with mode selection
//

svf_tick :: proc ( input  : f64,
	               cutoff : f64,
				   res    : f64,
                   lp     : ^f64,
                   bp     : ^f64,
                   hp     : ^f64 ) ->
                 ( out_lp : f64,
                   out_bp : f64,
                   out_hp : f64 ) {

    c := clamp( cutoff, 20.0, 12000.0 )
    f := min( 2.0 * math.sin( math.PI * c / f64( SAMPLE_RATE ) ), 0.95 )
    q := max( 1.0 - res, 0.05 )

    hp^  = input - lp^ - q * bp^
    bp^ += f * hp^
    lp^ += f * bp^

    bp^ = clamp( bp^, -10, 10 )
    lp^ = clamp( lp^, -10, 10 )

    return lp^, bp^, hp^
}

filter_select :: proc ( lp   : f64,
	                    bp   : f64,
						hp   : f64,
					    mode : Filter_Mode ) ->
                        f64 {

    switch mode {
    case .Lowpass :  return lp
    case .Bandpass : return bp
    case .Highpass : return hp
    case .Notch :    return lp + hp
    case .Peak :     return lp - hp
    }

    return lp
}

//
// Synthesize one particle sample
//

synth_particle :: proc ( p    : ^Particle,
	                     time : f64 ) ->
                       ( left  : f64,
                         right : f64 ) {

    if !p.alive {

    	return 0, 0
    }

    env   := envelope( p )
    dt    := 1.0 / f64( SAMPLE_RATE )
    p.age += dt

    if env <= 0 {

    	return 0, 0
    }

    // Pitch envelope
    freq := p.freq
    if p.use_pitch_env {

        progress := p.age / p.lifetime
        freq      = p.pitch_start + ( p.pitch_end - p.pitch_start ) * progress
    }

    // Vibrato
    vib  := p.vibrato_depth * math.sin( TAU * p.vibrato_rate * time )
    freq += p.detune + vib

    // FM modulation
    mod_signal     := math.sin( TAU * p.mod_phase )
    effective_freq := freq + p.phase_mod * mod_signal

    // Oscillator 1
    osc := oscillator( p.waveform, p.phase )

    // Oscillator 2 ( layered )
    if p.amp2 > 0 {

        osc2 := oscillator( p.waveform2, p.phase2 )
        osc = osc * ( 1.0 - p.amp2 ) + osc2 * p.amp2
    }

    // Crackle state ( for Crackle waveform particles )
    if p.waveform == .Crackle || p.waveform == .Noise {

        p.crackle_state = p.crackle_state * 0.99 + osc * 0.01
        osc = osc - p.crackle_state // Remove DC from noise
    }

    // Grain windowing
    grain_env : f64 = 1.0
    if p.use_grain {

        grain_env = grain_envelope( p.grain_phase )
    }

    // Filter 1
    lp, bp, hp := svf_tick( osc, p.filter_cutoff, p.filter_res,
                            & p.filter_lp, & p.filter_bp, & p.filter_hp )
    filtered := filter_select( lp, bp, hp, p.filter_mode )

    // Filter 2 - serial
    if p.use_filter2 {

        lp2, bp2, hp2 := svf_tick( filtered, p.f2_cutoff, p.f2_res,
                                   & p.f2_lp, & p.f2_bp, & p.f2_hp )
        filtered = filter_select( lp2, bp2, hp2, .Lowpass )
    }

    // Tremolo
    trem : f64 = 1.0
    if p.tremolo_depth > 0 {

        trem = 1.0 - p.tremolo_depth * 0.5 * ( 1.0 + math.sin( TAU * p.tremolo_rate * time ) )
    }

    // Combine
    sample := filtered * env * grain_env * trem * p.amp

    // Stereo pan - equal power
    pan_angle := ( p.pan + 1.0 ) * 0.25 * math.PI
    left  = sample * math.cos( pan_angle )
    right = sample * math.sin( pan_angle )

    // Advance phases
    p.phase += effective_freq * dt
    if p.phase > 1e6 {

    	p.phase -= math.floor( p.phase )
    }
    p.mod_phase += p.mod_freq * dt
    if p.mod_phase > 1e6 {

    	p.mod_phase -= math.floor( p.mod_phase )
    }
    if p.amp2 > 0 {

        p.phase2 += ( p.freq2 + vib ) * dt
        if p.phase2 > 1e6 {

        	p.phase2 -= math.floor( p.phase2 )
        }
    }

    // Grain phase
    if p.use_grain && p.grain_size > 0 {

        p.grain_phase += dt / p.grain_size
        if p.grain_phase >= 1.0 {

            p.grain_phase -= 1.0
            // Scatter on grain reset
            #partial switch p.kind {

            case .Dust, .Rain, .Fracture, .Glitch:
                p.freq += rand.float64_range( -30, 30 )
                p.pan = clamp( p.pan + rand.float64_range( -0.4, 0.4 ), -1, 1 )

            case:
                // no scatter

            }
        }
    }

    // 3D physics
    p.x += p.vx * dt
    p.y += p.vy * dt
    p.z += p.vz * dt
    p.pan = clamp( p.x, -1, 1 )

    // Soft boundaries
    if abs( p.x ) > 1.0 {

    	p.vx *= -0.7
        p.x = clamp( p.x, -1, 1 )
    }
    if abs( p.y ) > 1.0 {

    	p.vy *= -0.7
        p.y = clamp( p.y, -1, 1 )
    }
    if abs( p.z ) > 1.0 {

    	p.vz *= -0.7
        p.z = clamp( p.z, -1, 1 )
    }

    // Gravity toward center
    p.vx -= p.x * 0.015 * dt
    p.vy -= p.y * 0.015 * dt
    p.vz -= p.z * 0.01 * dt

    // Damping
    damp := 1.0 - 0.008 * dt
    p.vx *= damp
    p.vy *= damp
    p.vz *= damp

    // Filter modulation over lifetime
    progress := p.age / p.lifetime

    #partial switch p.kind {

    case .Resonant:
        p.filter_cutoff = 200.0 + 4000.0 * math.sin( math.PI * progress )

    case .Bass, .Magma:
        p.filter_cutoff = 60.0 + 300.0 * ( 1.0 - progress )

    case .Shimmer, .Crystal:
        p.filter_cutoff = 2000.0 + 8000.0 * progress

    case .Bell:
        p.filter_cutoff = 800.0 + 6000.0 * math.exp( -3.0 * progress )

    case .Pad, .Aurora:
        p.filter_cutoff = 300.0 + 2000.0 * ( 0.5 + 0.5 * math.sin( TAU * 0.08 * time ) )

    case .Wind:
        p.filter_cutoff = 200.0 + 3000.0 * ( 0.5 + 0.5 * math.sin( TAU * 0.15 * time + p.phase ) )

    case .Choir:
        p.filter_cutoff = 400.0 + 2500.0 * ( 0.5 + 0.5 * math.sin( TAU * 0.05 * time ) )

    case .Ocean:
        p.filter_cutoff = 100.0 + 1500.0 * ( 0.5 + 0.5 * math.sin( TAU * 0.03 * time ) )

    case .Thunder:
        p.filter_cutoff = 40.0 + 800.0 * math.exp( -2.0 * progress )

    case .Whale:
        p.filter_cutoff = 80.0 + 600.0 * ( 0.5 + 0.5 * math.sin( TAU * 0.07 * time ) )

    case .Ethereal:
        p.filter_cutoff = 500.0 + 4000.0 * ( 0.5 + 0.5 * math.sin( TAU * 0.12 * time ) )

    case .Swarm:
        p.filter_cutoff = 300.0 + 2000.0 * ( 0.5 + 0.5 * math.cos( TAU * 0.2 * time ) )

    case .Glitch:
        // staircase modulation
        step := math.floor( progress * 16.0 ) / 16.0
        p.filter_cutoff = 200.0 + 6000.0 * step

    case .Pulse_Engine:
        p.filter_cutoff = 100.0 + 3000.0 * ( 0.5 + 0.5 * math.sin( TAU * 2.0 * time ) )

    case:
        // keep

    }

    if p.age >= p.lifetime {

    	p.alive = false
    }

    return left, right
}

//
// Musical Scales - multiple modes for different moods
//

// C minor pentatonic across 6 octaves
penta_minor := [ ? ]f64 {

      32.70,   38.89,   43.65,   49.00,   58.27,   // C1
      65.41,   77.78,   87.31,   98.00,  116.54,   // C2
     130.81,  155.56,  174.61,  196.00,  233.08,   // C3
     261.63,  311.13,  349.23,  392.00,  466.16,   // C4
     523.25,  622.25,  698.46,  783.99,  932.33,   // C5
    1046.50, 1244.51, 1396.91, 1567.98, 1864.66,   // C6
}

// D dorian for jazzier passages
dorian := [ ? ]f64 {

     73.42,  82.41,  87.31,  98.00, 110.00, 123.47, 130.81, 146.83,   // D2
    164.81, 174.61, 196.00, 220.00, 246.94, 261.63, 293.66, 329.63,   // D3 - D4
    349.23, 392.00, 440.00, 493.88, 523.25, 587.33, 659.26, 698.46,   // D4 - D5
}

// Whole-tone scale for dreamlike sections
whole_tone := [ ? ]f64 {

     65.41,  73.42,  82.41,  92.50, 103.83, 116.54,   // C2
    130.81, 146.83, 164.81, 185.00, 207.65, 233.08,   // C3
    261.63, 293.66, 329.63, 369.99, 415.30, 466.16,   // C4
    523.25, 587.33, 659.26, 739.99, 830.61, 932.33,   // C5
}

// Harmonic series on C2
harm_series := [ ? ]f64 {

     65.41, 130.81, 196.22, 261.63, 327.03, 392.44, 457.84,  523.25,
    588.66, 654.06, 719.47, 784.88, 850.28, 915.69, 981.09, 1046.50,
}

//
// Particle spawning - 22 distinct voices
//

spawn_particle :: proc ( kind : Particle_Kind,
	                     time : f64 ) ->
                         Particle {

    p : Particle
    p.alive       = true
    p.kind        = kind
    p.age         = 0
    p.filter_mode = .Lowpass

    // Spatial
    p.x = rand.float64_range( -0.8, 0.8 )
    p.y = rand.float64_range( -0.8, 0.8 )
    p.z = rand.float64_range( -0.5, 0.5 )
    p.pan = p.x
    p.vx = rand.float64_range( -0.3, 0.3 )
    p.vy = rand.float64_range( -0.3, 0.3 )
    p.vz = rand.float64_range( -0.1, 0.1 )

    switch kind {

    // Drone
    case .Drone:
        p.waveform      = rand.choice( [ ]Waveform{ .Sine_Fold, .Supersaw, .Organ } )
        p.freq          = penta_minor[ rand.int_max( 10 ) ]
        p.amp           = rand.float64_range( 0.06, 0.12 )
        p.lifetime      = rand.float64_range( 8.0, 20.0 )
        p.attack        = rand.float64_range( 2.0, 5.0 )
        p.decay         = 1.0
        p.sustain_level = 0.7
        p.release       = rand.float64_range( 3.0, 6.0 )
        p.filter_cutoff = rand.float64_range( 150, 600 )
        p.filter_res    = rand.float64_range( 0.1, 0.3 )
        p.phase_mod     = rand.float64_range( 0, 20 )
        p.mod_freq      = p.freq * rand.float64_range( 0.995, 1.005 )
        p.detune        = rand.float64_range( -1, 1 )
        p.vibrato_rate  = rand.float64_range( 3, 6 )
        p.vibrato_depth = rand.float64_range( 0.3, 1.5 )
        p.tremolo_rate  = rand.float64_range( 0.1, 0.5 )
        p.tremolo_depth = rand.float64_range( 0, 0.15 )

    // Shimmer
    case .Shimmer:
        p.waveform      = rand.choice( [ ]Waveform{ .Sine, .Triangle, .Harmonic_Series } )
        p.freq          = penta_minor[ 15 + rand.int_max( 15 ) ]
        p.amp           = rand.float64_range( 0.02, 0.06 )
        p.lifetime      = rand.float64_range( 1.0, 5.0 )
        p.attack        = rand.float64_range( 0.02, 0.15 )
        p.decay         = rand.float64_range( 0.1, 0.4 )
        p.sustain_level = 0.35
        p.release       = rand.float64_range( 0.5, 2.0 )
        p.filter_cutoff = rand.float64_range( 3000, 10000 )
        p.filter_res    = rand.float64_range( 0.3, 0.6 )
        p.use_grain     = true
        p.grain_size    = rand.float64_range( 0.02, 0.1 )
        p.detune        = rand.float64_range( -5, 5 )
        p.vibrato_rate  = rand.float64_range( 6, 14 )
        p.vibrato_depth = rand.float64_range( 1, 6 )

    // Bass
    case .Bass:
        p.waveform      = rand.choice( [ ]Waveform{ .Saw, .Square, .Soft_Clip, .Supersaw } )
        p.freq          = penta_minor[ rand.int_max( 5 ) ]
        p.amp           = rand.float64_range( 0.10, 0.20 )
        p.lifetime      = rand.float64_range( 5.0, 12.0 )
        p.attack        = rand.float64_range( 0.5, 2.0 )
        p.decay         = 1.5
        p.sustain_level = 0.55
        p.release       = rand.float64_range( 1.5, 4.0 )
        p.filter_cutoff = rand.float64_range( 50, 250 )
        p.filter_res    = rand.float64_range( 0.3, 0.5 )
        p.detune        = rand.float64_range( -0.5, 0.5 )
        p.vibrato_rate  = rand.float64_range( 0.3, 1.5 )
        p.vibrato_depth = rand.float64_range( 0.1, 0.8 )
        p.phase_mod     = rand.float64_range( 0, 8 )
        p.mod_freq      = p.freq * 0.5

    // Resonant
    case .Resonant:
        p.waveform      = .Noise
        p.freq          = rand.float64_range( 100, 2000 )
        p.amp           = rand.float64_range( 0.03, 0.08 )
        p.lifetime      = rand.float64_range( 4.0, 10.0 )
        p.attack        = rand.float64_range( 0.3, 1.5 )
        p.decay         = 0.5
        p.sustain_level = 0.5
        p.release       = rand.float64_range( 1.0, 3.0 )
        p.filter_cutoff = rand.float64_range( 200, 4000 )
        p.filter_res    = rand.float64_range( 0.7, 0.9 )
        p.filter_mode   = .Bandpass

    // Dust
    case .Dust:
        p.waveform      = rand.choice( [ ]Waveform{ .Noise, .Pulse, .Crackle } )
        p.freq          = rand.float64_range( 800, 10000 )
        p.amp           = rand.float64_range( 0.01, 0.04 )
        p.lifetime      = rand.float64_range( 0.3, 2.0 )
        p.attack        = 0.001
        p.decay         = 0.01
        p.sustain_level = 0.25
        p.release       = rand.float64_range( 0.05, 0.4 )
        p.filter_cutoff = rand.float64_range( 2000, 10000 )
        p.filter_res    = rand.float64_range( 0.1, 0.4 )
        p.use_grain     = true
        p.grain_size    = rand.float64_range( 0.003, 0.02 )

    // Bell
    case .Bell:
        p.waveform      = rand.choice( [ ]Waveform{ .Sine, .Metallic } )
        p.freq          = penta_minor[ 10 + rand.int_max( 15 ) ]
        p.amp           = rand.float64_range( 0.03, 0.08 )
        p.lifetime      = rand.float64_range( 3.0, 8.0 )
        p.attack        = 0.003
        p.decay         = rand.float64_range( 0.5, 1.5 )
        p.sustain_level = 0.15
        p.release       = rand.float64_range( 1.5, 4.0 )
        p.filter_cutoff = rand.float64_range( 1000, 8000 )
        p.filter_res    = rand.float64_range( 0.2, 0.5 )
        p.use_grain     = true
        p.grain_size    = rand.float64_range( 0.05, 0.3 )
        p.phase_mod     = rand.float64_range( 80, 300 )
        p.mod_freq      = p.freq * rand.float64_range( 1.4, 3.1 )
        p.vibrato_rate  = rand.float64_range( 4, 9 )
        p.vibrato_depth = rand.float64_range( 0.5, 3 )

    // PAD
    case .Pad:
        p.waveform      = rand.choice( [ ]Waveform{ .Sine, .Triangle, .Sine_Fold, .Supersaw, .Organ } )
        p.freq          = penta_minor[ 5 + rand.int_max( 15 ) ]
        p.amp           = rand.float64_range( 0.04, 0.10 )
        p.lifetime      = rand.float64_range( 10.0, 20.0 )
        p.attack        = rand.float64_range( 3.0, 6.0 )
        p.decay         = 2.0
        p.sustain_level = 0.6
        p.release       = rand.float64_range( 3.0, 7.0 )
        p.filter_cutoff = rand.float64_range( 200, 1500 )
        p.filter_res    = rand.float64_range( 0.15, 0.4 )
        p.detune        = rand.float64_range( -3, 3 )
        p.vibrato_rate  = rand.float64_range( 2, 5 )
        p.vibrato_depth = rand.float64_range( 1, 4 )
        p.phase_mod     = rand.float64_range( 0, 15 )
        p.mod_freq      = p.freq * rand.float64_range( 1.99, 2.01 )
        p.tremolo_rate  = rand.float64_range( 0.05, 0.3 )
        p.tremolo_depth = rand.float64_range( 0, 0.2 )

        // Layer a second oscillator
        p.waveform2     = .Triangle
        p.freq2         = p.freq * 2.0 + rand.float64_range( -1, 1 )
        p.amp2          = rand.float64_range( 0.1, 0.3 )

    // Choir
    case .Choir:
        p.waveform      = .Formant
        p.freq          = penta_minor[ 5 + rand.int_max( 10 ) ]
        p.amp           = rand.float64_range( 0.05, 0.10 )
        p.lifetime      = rand.float64_range( 6.0, 15.0 )
        p.attack        = rand.float64_range( 1.5, 4.0 )
        p.decay         = 1.0
        p.sustain_level = 0.6
        p.release       = rand.float64_range( 2.0, 5.0 )
        p.filter_cutoff = rand.float64_range( 400, 2500 )
        p.filter_res    = rand.float64_range( 0.4, 0.7 )
        p.filter_mode   = .Bandpass
        p.vibrato_rate  = rand.float64_range( 4, 7 )
        p.vibrato_depth = rand.float64_range( 2, 8 )
        p.tremolo_rate  = rand.float64_range( 3, 6 )
        p.tremolo_depth = rand.float64_range( 0.1, 0.3 )
        p.waveform2     = .Sine
        p.freq2         = p.freq * rand.float64_range( 1.99, 2.01 )
        p.amp2          = 0.2

    // Rain
    case .Rain:
        p.waveform      = rand.choice( [ ]Waveform{ .Noise, .Crackle, .Pulse } )
        p.freq          = rand.float64_range( 2000, 12000 )
        p.amp           = rand.float64_range( 0.008, 0.025 )
        p.lifetime      = rand.float64_range( 0.1, 0.8 )
        p.attack        = 0.001
        p.decay         = 0.005
        p.sustain_level = 0.2
        p.release       = rand.float64_range( 0.02, 0.2 )
        p.filter_cutoff = rand.float64_range( 3000, 10000 )
        p.filter_res    = rand.float64_range( 0.2, 0.5 )
        p.filter_mode   = .Highpass
        p.use_grain     = true
        p.grain_size    = rand.float64_range( 0.002, 0.01 )

    // Thunder
    case .Thunder:
        p.waveform      = .Noise
        p.freq          = rand.float64_range( 20, 80 )
        p.amp           = rand.float64_range( 0.12, 0.25 )
        p.lifetime      = rand.float64_range( 3.0, 8.0 )
        p.attack        = rand.float64_range( 0.01, 0.1 )
        p.decay         = rand.float64_range( 0.5, 2.0 )
        p.sustain_level = 0.3
        p.release       = rand.float64_range( 1.0, 4.0 )
        p.filter_cutoff = rand.float64_range( 30, 200 )
        p.filter_res    = rand.float64_range( 0.3, 0.6 )
        p.use_filter2   = true
        p.f2_cutoff     = rand.float64_range( 40, 300 )
        p.f2_res        = 0.3
        p.phase_mod     = rand.float64_range( 5, 30 )
        p.mod_freq      = rand.float64_range( 0.5, 3 )

    // Wind
    case .Wind:
        p.waveform      = .Noise
        p.freq          = rand.float64_range( 100, 1000 )
        p.amp           = rand.float64_range( 0.03, 0.08 )
        p.lifetime      = rand.float64_range( 5.0, 15.0 )
        p.attack        = rand.float64_range( 1.0, 4.0 )
        p.decay         = 1.0
        p.sustain_level = 0.5
        p.release       = rand.float64_range( 2.0, 5.0 )
        p.filter_cutoff = rand.float64_range( 200, 3000 )
        p.filter_res    = rand.float64_range( 0.5, 0.8 )
        p.filter_mode   = .Bandpass
        p.use_filter2   = true
        p.f2_cutoff     = rand.float64_range( 100, 2000 )
        p.f2_res        = 0.4

    // Crystal
    case .Crystal:
        p.waveform      = rand.choice( [ ]Waveform{ .Sine, .Metallic, .Harmonic_Series } )
        p.freq          = penta_minor[ 20 + rand.int_max( 10 ) ]
        p.amp           = rand.float64_range( 0.02, 0.05 )
        p.lifetime      = rand.float64_range( 2.0, 7.0 )
        p.attack        = 0.002
        p.decay         = rand.float64_range( 0.2, 0.8 )
        p.sustain_level = 0.1
        p.release       = rand.float64_range( 1.0, 4.0 )
        p.filter_cutoff = rand.float64_range( 4000, 10000 )
        p.filter_res    = rand.float64_range( 0.3, 0.6 )
        p.use_grain     = true
        p.grain_size    = rand.float64_range( 0.03, 0.15 )
        p.phase_mod     = rand.float64_range( 100, 500 )
        p.mod_freq      = p.freq * rand.float64_range( 2.0, 5.0 )
        p.vibrato_rate  = rand.float64_range( 5, 12 )
        p.vibrato_depth = rand.float64_range( 2, 8 )

    // Whale
    case .Whale:
        p.waveform      = rand.choice( [ ]Waveform{ .Sine, .Sine_Fold, .Phase_Dist } )
        p.freq          = rand.float64_range( 40, 200 )
        p.amp           = rand.float64_range( 0.06, 0.14 )
        p.lifetime      = rand.float64_range( 8.0, 20.0 )
        p.attack        = rand.float64_range( 1.0, 3.0 )
        p.decay         = 2.0
        p.sustain_level = 0.5
        p.release       = rand.float64_range( 2.0, 6.0 )
        p.filter_cutoff = rand.float64_range( 80, 600 )
        p.filter_res    = rand.float64_range( 0.3, 0.6 )
        p.phase_mod     = rand.float64_range( 10, 60 )
        p.mod_freq      = rand.float64_range( 0.1, 0.5 )    // Very slow FM
        p.vibrato_rate  = rand.float64_range( 0.5, 2.0 )
        p.vibrato_depth = rand.float64_range( 5, 25 )
        p.use_pitch_env = true
        p.pitch_start   = p.freq
        p.pitch_end     = p.freq * rand.float64_range( 0.5, 2.0 )

    // Glitch
    case .Glitch:
        p.waveform      = rand.choice( [ ]Waveform{ .Square, .Pulse, .Noise, .Chirp } )
        p.freq          = rand.float64_range( 100, 5000 )
        p.amp           = rand.float64_range( 0.02, 0.05 )
        p.lifetime      = rand.float64_range( 0.5, 3.0 )
        p.attack        = 0.001
        p.decay         = 0.02
        p.sustain_level = 0.4
        p.release       = rand.float64_range( 0.05, 0.5 )
        p.filter_cutoff = rand.float64_range( 500, 8000 )
        p.filter_res    = rand.float64_range( 0.5, 0.85 )
        p.filter_mode   = rand.choice( [ ]Filter_Mode{ .Bandpass, .Highpass, .Peak } )
        p.use_grain     = true
        p.grain_size    = rand.float64_range( 0.005, 0.05 )
        p.phase_mod     = rand.float64_range( 50, 300 )
        p.mod_freq      = rand.float64_range( 10, 200 )

    // Meteor
    case .Meteor:
        p.waveform      = rand.choice( [ ]Waveform{ .Noise, .Chirp, .Saw } )
        p.freq          = rand.float64_range( 2000, 8000 )
        p.amp           = rand.float64_range( 0.04, 0.10 )
        p.lifetime      = rand.float64_range( 1.5, 5.0 )
        p.attack        = 0.01
        p.decay         = rand.float64_range( 0.3, 1.0 )
        p.sustain_level = 0.2
        p.release       = rand.float64_range( 0.5, 2.0 )
        p.filter_cutoff = rand.float64_range( 1000, 8000 )
        p.filter_res    = rand.float64_range( 0.3, 0.6 )
        p.use_pitch_env = true
        p.pitch_start   = rand.float64_range( 3000, 10000 )
        p.pitch_end     = rand.float64_range( 30, 100 )
        p.use_filter2   = true
        p.f2_cutoff     = 4000
        p.f2_res        = 0.3

    // Swarm
    case .Swarm:
        p.waveform      = rand.choice( [ ]Waveform{ .Saw, .Square, .Supersaw } )
        p.freq          = penta_minor[ 10 + rand.int_max( 10 ) ]
        p.amp           = rand.float64_range( 0.02, 0.05 )
        p.lifetime      = rand.float64_range( 3.0, 8.0 )
        p.attack        = rand.float64_range( 0.1, 0.5 )
        p.decay         = 0.5
        p.sustain_level = 0.5
        p.release       = rand.float64_range( 0.5, 2.0 )
        p.filter_cutoff = rand.float64_range( 300, 3000 )
        p.filter_res    = rand.float64_range( 0.3, 0.6 )
        p.detune        = rand.float64_range( -10, 10 )
        p.vibrato_rate  = rand.float64_range( 8, 20 )
        p.vibrato_depth = rand.float64_range( 3, 15 )
        p.waveform2     = .Saw
        p.freq2         = p.freq + rand.float64_range( -5, 5 )
        p.amp2          = 0.4

    // Ocean
    case .Ocean:
        p.waveform      = .Noise
        p.freq          = rand.float64_range( 40, 500 )
        p.amp           = rand.float64_range( 0.04, 0.10 )
        p.lifetime      = rand.float64_range( 8.0, 20.0 )
        p.attack        = rand.float64_range( 2.0, 5.0 )
        p.decay         = 2.0
        p.sustain_level = 0.5
        p.release       = rand.float64_range( 3.0, 6.0 )
        p.filter_cutoff = rand.float64_range( 100, 1500 )
        p.filter_res    = rand.float64_range( 0.2, 0.5 )
        p.use_filter2   = true
        p.f2_cutoff     = rand.float64_range( 50, 800 )
        p.f2_res        = 0.3
        p.tremolo_rate  = rand.float64_range( 0.05, 0.15 )
        p.tremolo_depth = rand.float64_range( 0.2, 0.5 )

    // Pulse engine
    case .Pulse_Engine:
        p.waveform      = rand.choice( [ ]Waveform{ .Pulse, .Square, .Soft_Clip } )
        p.freq          = penta_minor[ rand.int_max( 10 ) ]
        p.amp           = rand.float64_range( 0.03, 0.07 )
        p.lifetime      = rand.float64_range( 4.0, 10.0 )
        p.attack        = 0.01
        p.decay         = 0.1
        p.sustain_level = 0.6
        p.release       = rand.float64_range( 0.5, 2.0 )
        p.filter_cutoff = rand.float64_range( 200, 2000 )
        p.filter_res    = rand.float64_range( 0.4, 0.7 )
        p.use_grain     = true
        p.grain_size    = rand.float64_range( 0.05, 0.2 )
        p.tremolo_rate  = rand.float64_range( 2, 8 )
        p.tremolo_depth = rand.float64_range( 0.3, 0.8 )
        p.phase_mod     = rand.float64_range( 10, 50 )
        p.mod_freq      = rand.float64_range( 1, 5 )

    // Ethereal
    case .Ethereal:
        p.waveform      = rand.choice( [ ]Waveform{ .Sine, .Harmonic_Series, .Phase_Dist } )
        p.freq          = whole_tone[ rand.int_max( len( whole_tone ) ) ]
        p.amp           = rand.float64_range( 0.03, 0.07 )
        p.lifetime      = rand.float64_range( 8.0, 18.0 )
        p.attack        = rand.float64_range( 2.0, 5.0 )
        p.decay         = 2.0
        p.sustain_level = 0.5
        p.release       = rand.float64_range( 3.0, 6.0 )
        p.filter_cutoff = rand.float64_range( 500, 4000 )
        p.filter_res    = rand.float64_range( 0.2, 0.5 )
        p.vibrato_rate  = rand.float64_range( 3, 7 )
        p.vibrato_depth = rand.float64_range( 2, 8 )
        p.phase_mod     = rand.float64_range( 5, 40 )
        p.mod_freq      = p.freq * rand.float64_range( 1.498, 1.502 ) // Aproximatly golden ratio
        p.waveform2     = .Sine
        p.freq2         = p.freq * 3.0
        p.amp2          = 0.15

    // Magma
    case .Magma:
        p.waveform      = rand.choice( [ ]Waveform{ .Soft_Clip, .Sine_Fold, .Noise } )
        p.freq          = rand.float64_range( 20, 60 )
        p.amp           = rand.float64_range( 0.08, 0.18 )
        p.lifetime      = rand.float64_range( 5.0, 12.0 )
        p.attack        = rand.float64_range( 0.3, 1.5 )
        p.decay         = 2.0
        p.sustain_level = 0.4
        p.release       = rand.float64_range( 2.0, 5.0 )
        p.filter_cutoff = rand.float64_range( 30, 150 )
        p.filter_res    = rand.float64_range( 0.4, 0.7 )
        p.use_filter2   = true
        p.f2_cutoff     = rand.float64_range( 20, 100 )
        p.f2_res        = 0.5
        p.phase_mod     = rand.float64_range( 5, 25 )
        p.mod_freq      = rand.float64_range( 0.2, 2.0 )
        p.tremolo_rate  = rand.float64_range( 0.3, 1.5 )
        p.tremolo_depth = rand.float64_range( 0.2, 0.5 )

    // Aurora
    case .Aurora:
        p.waveform      = rand.choice( [ ]Waveform{ .Sine, .Triangle, .Organ, .Harmonic_Series } )
        p.freq          = penta_minor[ 10 + rand.int_max( 15 ) ]
        p.amp           = rand.float64_range( 0.03, 0.07 )
        p.lifetime      = rand.float64_range( 10.0, 22.0 )
        p.attack        = rand.float64_range( 3.0, 7.0 )
        p.decay         = 2.0
        p.sustain_level = 0.55
        p.release       = rand.float64_range( 4.0, 8.0 )
        p.filter_cutoff = rand.float64_range( 300, 2000 )
        p.filter_res    = rand.float64_range( 0.15, 0.35 )
        p.detune        = rand.float64_range( -2, 2 )
        p.vibrato_rate  = rand.float64_range( 1, 4 )
        p.vibrato_depth = rand.float64_range( 1, 5 )
        p.tremolo_rate  = rand.float64_range( 0.02, 0.1 )
        p.tremolo_depth = rand.float64_range( 0.1, 0.3 )
        p.waveform2     = .Sine
        p.freq2         = p.freq * 1.5        // Perfect fifth
        p.amp2          = rand.float64_range( 0.1, 0.25 )
        p.phase_mod     = rand.float64_range( 0, 10 )
        p.mod_freq      = p.freq * 2.0

    // Fracture
    case .Fracture:
        p.waveform      = rand.choice( [ ]Waveform{ .Noise, .Crackle, .Pulse, .Chirp } )
        p.freq          = rand.float64_range( 200, 6000 )
        p.amp           = rand.float64_range( 0.02, 0.06 )
        p.lifetime      = rand.float64_range( 0.3, 2.0 )
        p.attack        = 0.001
        p.decay         = 0.02
        p.sustain_level = 0.3
        p.release       = rand.float64_range( 0.05, 0.5 )
        p.filter_cutoff = rand.float64_range( 500, 8000 )
        p.filter_res    = rand.float64_range( 0.3, 0.7 )
        p.filter_mode   = rand.choice( [ ]Filter_Mode{ .Highpass, .Bandpass, .Peak } )
        p.use_grain     = true
        p.grain_size    = rand.float64_range( 0.002, 0.015 )
        p.use_pitch_env = true
        p.pitch_start   = p.freq
        p.pitch_end     = p.freq * rand.float64_range( 0.3, 3.0 )
    }

    return p
}

//
// WAV writer
//

write_wav :: proc ( filename  : string,
	                samples_l : [ ]f64,
					samples_r : [ ]f64 ) ->
                    bool {

    n := len( samples_l )
    data_size := u32( n * NUM_CHANNELS * ( BITS_PER_SAMPLE / 8 ) )
    file_size := 36 + data_size

    buf := make( [ ]byte, int( file_size + 8 ) )
    defer delete( buf )
    pos := 0

    w_str :: proc ( buf : [ ]byte,
                    pos : ^int,
                    s   : string ) {

        for i in 0 ..< len( s ) {

        	buf[ pos^ ] = s[ i ]
            pos^ += 1
        }
    }

    w_u32 :: proc ( buf : [ ]byte,
                    pos : ^int,
                    v   : u32 ) {

        buf[ pos^ ]     = byte( v )
        buf[ pos^ + 1 ] = byte( v >> 8 )
        buf[ pos^ + 2 ] = byte( v >> 16 )
        buf[ pos^ + 3 ] = byte( v >> 24 )
        pos^ += 4
    }

    w_u16 :: proc ( buf : [ ]byte,
                    pos : ^int,
                    v   : u16 ) {

        buf[ pos^ ]     = byte( v )
        buf[ pos^ + 1 ] = byte( v >> 8 )
        pos^ += 2
    }

    w_i16 :: proc ( buf : [ ]byte,
                    pos : ^int,
                    v   : i16 ) {

        uv             := transmute( u16 )v
        buf[ pos^ ]     = byte( uv )
        buf[ pos^ + 1 ] = byte( uv >> 8 )
        pos^ += 2
    }

    w_str( buf, &pos, "RIFF" )
    w_u32( buf, &pos, file_size )
    w_str( buf, &pos, "WAVE" )
    w_str( buf, &pos, "fmt " )
    w_u32( buf, &pos, 16 )
    w_u16( buf, &pos, 1 )
    w_u16( buf, &pos, NUM_CHANNELS )
    w_u32( buf, &pos, SAMPLE_RATE )
    w_u32( buf, &pos, u32( SAMPLE_RATE * NUM_CHANNELS * BITS_PER_SAMPLE / 8 ) )
    w_u16( buf, &pos, u16( NUM_CHANNELS * BITS_PER_SAMPLE / 8 ) )
    w_u16( buf, &pos, BITS_PER_SAMPLE )
    w_str( buf, &pos, "data" )
    w_u32( buf, &pos, data_size )

    for i in 0 ..< n {

        l := math.tanh( samples_l[ i ] )
        r := math.tanh( samples_r[ i ] )
        w_i16( buf, & pos, i16( clamp( l * 32000.0, -32767, 32767 ) ) )
        w_i16( buf, & pos, i16( clamp( r * 32000.0, -32767, 32767 ) ) )
    }

    return os.write_entire_file( filename, buf[ : pos ] )
}
