package particle_synthesis_engine

import "core:fmt"
import "core:math"
import "core:math/rand"

SAMPLE_RATE     :: 44100
NUM_CHANNELS    :: 2
BITS_PER_SAMPLE :: 16
// DURATION_SEC    :: 50.0   // 50 seconds  - For tests
// DURATION_SEC    :: 135.0  // 135 seconds - For Study composition of all the 22 types of particles
DURATION_SEC    :: 180.0     // 3 minutes   - For Other_Worlds composition
MAX_PARTICLES   :: 1024

start_soundscape_generation :: proc ( composition : proc ( ) -> ( string, [ dynamic ]Spawn_Event ),
                                      output_filename : string ) {

    rand.reset( 42 )

    // Chooses the composition.
    composition_name, schedule := composition( )
    defer delete( schedule )

    fmt.printfln( "Composition : %s\n", composition_name )
    fmt.printfln( "Scheduled %d particle events across %.0f seconds",
                  len( schedule ), DURATION_SEC )

    samples_l := make( [ ]f64, TOTAL_SAMPLES )
    samples_r := make( [ ]f64, TOTAL_SAMPLES )
    defer delete( samples_l )
    defer delete( samples_r )

    particles := make( [ ]Particle, MAX_PARTICLES )
    defer delete( particles )
    next_event := 0

    reverb := new( Reverb )
    defer free( reverb )
    reverb_init( reverb, wet = 0.38, dry = 0.62 )

    pp_delay := new( Ping_Pong )
    defer free( pp_delay )
    pingpong_init( pp_delay )

    dc_il : f64
    dc_ir : f64
    dc_ol : f64
    dc_or : f64

    fmt.printfln( "Rendering %d:%02d at %d Hz stereo...\n",
                  int( DURATION_SEC ) / 60, int( DURATION_SEC ) % 60, SAMPLE_RATE )

    for i in 0 ..< TOTAL_SAMPLES {

        time := f64( i ) / f64( SAMPLE_RATE )

        // Spawn the particles
        for next_event < len( schedule ) && schedule[ next_event ].time <= time {

            evt := schedule[ next_event ]
            for j in 0 ..< MAX_PARTICLES {

                if !particles[ j ].alive {

                    particles[ j ] = spawn_particle( evt.kind, time )
                    break
                }
            }
            next_event += 1
        }

        // Synthesize
        mix_l : f64
        mix_r : f64
        for j in 0 ..< MAX_PARTICLES {

            if particles[ j ].alive {

                l, r := synth_particle( & particles[ j ], time )
                mix_l += l
                mix_r += r
            }
        }

        // Global amplitude envelope :
        // fade in and fade out at boundaries of the wav file.
        if time < 2.0 {

            fade := time / 2.0
            mix_l *= fade
            mix_r *= fade
        }

        if time > DURATION_SEC - 5.0 {

            fade := ( DURATION_SEC - time ) / 5.0
            mix_l *= fade
            mix_r *= fade
        }

        // Ping-pong delay
        mix_l, mix_r = pingpong_process( pp_delay, mix_l, mix_r )

        // Reverb
        mix_l, mix_r = reverb_process( reverb, mix_l, mix_r )

        // DC blocker
        dc_coeff :: 0.9995
        ol  := mix_l - dc_il + dc_coeff * dc_ol
        or_ := mix_r - dc_ir + dc_coeff * dc_or
        dc_il = mix_l
        dc_ir = mix_r
        dc_ol = ol
        dc_or = or_

        samples_l[ i ] = ol
        samples_r[ i ] = or_

        // Progress
        if i % ( SAMPLE_RATE * 10 ) == 0 && i > 0 {

            sec := i / SAMPLE_RATE
            fmt.printfln( "  %d:%02d / %d:%02d  ( %.0f%% )",
                          sec / 60, sec % 60, int( DURATION_SEC ) / 60, int( DURATION_SEC ) % 60,
                          f64( i ) / f64( TOTAL_SAMPLES ) * 100 )
        }
    }

    // Normalize
    fmt.printfln("\nNormalizing...")
    peak : f64 = 0
    for i in 0 ..< TOTAL_SAMPLES {

        peak = max( peak, abs( samples_l[ i ] ) )
        peak = max( peak, abs( samples_r[ i ] ) )
    }

    if peak > 0 {

        gain := 0.92 / peak
        for i in 0 ..< TOTAL_SAMPLES {

            samples_l[ i ] *= gain
            samples_r[ i ] *= gain
        }

        fmt.printfln("  Peak : %.4f -> normalized with gain %.2fx\n", peak, gain )
    }

    // Write to disk the output filename
    fmt.printfln("==>> Writing %s...", output_filename )
    if write_wav( output_filename, samples_l, samples_r ) {

        fmt.printfln( "   %s generated!", output_filename )
        fmt.printfln( "   Duration: %d:%02d | %d Hz 16-bit stereo\n\n",
            int( DURATION_SEC ) / 60, int( DURATION_SEC ) % 60, SAMPLE_RATE )

        fmt.printfln( "Play in Linux with : aplay %s", output_filename )
        fmt.printfln( "                or : ffplay %s\n", output_filename )
        fmt.printfln( "To compress in MP3 : ffmpeg -i %s -ab 384k %s.mp3\n",
                      output_filename, output_filename[ 0 : len( output_filename ) - 4 ] )
    } else {

        fmt.eprintln( "ERROR : Error writing WAV file!" )
    }
}
