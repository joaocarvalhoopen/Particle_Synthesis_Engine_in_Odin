package particle_synthesis_engine

import "core:fmt"
import "core:math"
import "core:slice"
import "core:math/rand"


//
//  Composition 000
//  Study all 22 particle types
//  across 2:15



//
//  Composition 001
//  Other Worlds - Soundscape composition - 12 overlapping sections across 3 minutes
//

//  12-movement composition across 3:00
//
//  Genesis -> Emergence -> Deep Space -> Storm Building ->
//  Cataclysm -> Eye of the Storm -> Resurgence -> Cathedral -> Grand Culmination -> Dissolution ->
//  Afterglow -> Silence
//
//  624 particle events
//  32 MB WAV

// Spawn burst of particles
burst :: proc ( e           : ^[ dynamic ]Spawn_Event,
	            start       : f64,
				end         : f64,
			    interval_lo : f64,
				interval_hi : f64,
                kinds       : [ ]Particle_Kind,
                probability : f64 = 1.0 ) {

    for t := start; t < end; t += rand.float64_range( interval_lo, interval_hi ) {

        if rand.float64( ) < probability {

            append( e, Spawn_Event{ t, rand.choice( kinds ) } )
        }
    }
}

// Composition 000 Study

build_schedule_composition_all_22_particle_types_000 :: proc ( ) ->
                                                             ( composition_name : string,
                                                               e                : [ dynamic ]Spawn_Event ) {

    composition_name = "All 22 particle types"

    // Pre allocation.
    e = make( [ dynamic ]Spawn_Event, 0, 1000 )

	append( & e, Spawn_Event{   5, .Drone } )
	append( & e, Spawn_Event{  10, .Shimmer } )
	append( & e, Spawn_Event{  15, .Bass } )
	append( & e, Spawn_Event{  20, .Resonant } )
	append( & e, Spawn_Event{  25, .Dust } )
	append( & e, Spawn_Event{  30, .Bell } )
	append( & e, Spawn_Event{  35, .Pad } )
	append( & e, Spawn_Event{  40, .Choir } )
	append( & e, Spawn_Event{  45, .Rain } )
	append( & e, Spawn_Event{  50, .Thunder } )
	append( & e, Spawn_Event{  55, .Wind } )
	append( & e, Spawn_Event{  60, .Crystal } )
	append( & e, Spawn_Event{  70, .Whale } )
	append( & e, Spawn_Event{  80, .Glitch } )
	append( & e, Spawn_Event{  90, .Meteor } )
	append( & e, Spawn_Event{  95, .Swarm } )
	append( & e, Spawn_Event{ 100, .Ocean } )
	append( & e, Spawn_Event{ 105, .Pulse_Engine } )
	append( & e, Spawn_Event{ 110, .Ethereal } )
	append( & e, Spawn_Event{ 115, .Magma } )
	append( & e, Spawn_Event{ 120, .Aurora } )
	append( & e, Spawn_Event{ 125, .Fracture } )

	// Sort events by time
	slice.sort_by( e[ : ], proc( a : Spawn_Event, b : Spawn_Event ) -> bool { return a.time < b.time } )

	return composition_name, e
}

// Composition 001  Other Worlds

build_schedule_composition_other_worlds_001 :: proc ( ) ->
                                                    ( composition_name : string,
                                                      e                : [ dynamic ]Spawn_Event ) {

    composition_name = "Other worlds in 12 movements"
    // Pre allocation.
    e = make( [ dynamic ]Spawn_Event, 0, 1000 )

    // 1. Genesis   0 - 20 seg : Ocean and wind emerge from silence
    burst( & e, 0, 15, 1.0, 3.0, { .Ocean, .Wind } )
    burst( & e, 3, 20, 0.5, 2.0, { .Dust, .Rain }, 0.5 )
    burst( & e, 8, 20, 2.0, 5.0, { .Drone } )

    // 2. Emergence   15 - 35 seg : Drones and pads swell in
    burst( & e, 15, 35, 1.0, 3.0, { .Drone, .Drone, .Pad } )
    burst( & e, 18, 35, 0.8, 2.0, { .Bass, .Magma }, 0.6 )
    burst( & e, 20, 30, 1.5, 4.0, { .Whale } )
    burst( & e, 22, 35, 0.5, 1.5, { .Dust, .Rain }, 0.4 )

    // 3. Deep space  30 - 50 seg : Ethereal + crystal + bells
    burst( & e, 30, 50, 0.8, 2.5, { .Ethereal, .Aurora, .Pad } )
    burst( & e, 32, 50, 0.3, 1.0, { .Crystal, .Bell, .Shimmer } )
    burst( & e, 35, 50, 1.0, 3.0, { .Drone }, 0.5 )
    burst( & e, 38, 48, 0.5, 1.5, { .Dust, .Fracture }, 0.3 )

    // 4. Storm building  45 - 70 seg : Thunder and chaos creep in
    burst( & e, 45, 65, 2.0, 6.0, { .Thunder } )
    burst( & e, 48, 70, 0.5, 1.5, { .Wind, .Ocean } )
    burst( & e, 50, 70, 0.3, 0.8, { .Rain, .Dust, .Fracture } )
    burst( & e, 50, 70, 1.0, 2.5, { .Drone, .Bass, .Magma } )
    burst( & e, 55, 70, 0.8, 2.0, { .Resonant, .Swarm }, 0.5 )

    // 5. Cataclysm  65 - 90 seg : Peak intensity - everything at once
    burst( & e, 65, 90, 0.15, 0.5, {
        .Drone, .Shimmer, .Bass, .Resonant, .Dust, .Bell, .Pad,
        .Thunder, .Crystal, .Swarm, .Glitch, .Meteor, .Fracture,
    	} )
    burst( & e, 70, 85, 0.3, 1.0, { .Choir, .Ethereal, .Aurora } )
    burst( & e, 72, 88, 0.2, 0.6, { .Rain, .Dust, .Fracture, .Glitch } )
    burst( & e, 75, 85, 1.0, 3.0, { .Thunder, .Magma } )
    burst( & e, 78, 88, 0.5, 1.5, { .Pulse_Engine, .Swarm, .Meteor } )

    // 6. Eye of the storm   85 - 100 seg : Sudden thinning - only pads + whales
    burst( & e, 88, 100, 2.0, 5.0, { .Pad, .Whale, .Aurora } )
    burst( & e, 90, 100, 1.0, 3.0, { .Dust }, 0.3 )
    burst( & e, 92, 100, 3.0, 7.0, { .Drone } )

    // 7. Resurgence  95 - 115 seg : Builds back with new textures
    burst( & e, 95, 115, 0.8, 2.0, { .Drone, .Pad, .Choir } )
    burst( & e, 98, 115, 0.5, 1.5, { .Shimmer, .Crystal, .Bell } )
    burst( & e, 100, 115, 0.3, 1.0, { .Rain, .Dust, .Fracture }, 0.5 )
    burst( & e, 102, 115, 1.0, 3.0, { .Bass, .Magma, .Pulse_Engine } )
    burst( & e, 105, 115, 0.5, 1.5, { .Swarm, .Glitch, .Meteor }, 0.4 )

    // 8. Cathedral  110 - 135 seg : Massive reverberant choir + bells
    burst( & e, 110, 135, 0.5, 1.5, { .Choir, .Choir, .Bell, .Ethereal } )
    burst( & e, 112, 135, 0.8, 2.0, { .Pad, .Aurora, .Drone } )
    burst( & e, 115, 130, 0.3, 0.8, { .Shimmer, .Crystal } )
    burst( & e, 118, 135, 1.5, 4.0, { .Whale, .Ocean } )
    burst( & e, 120, 130, 0.5, 1.5, { .Dust, .Rain }, 0.4 )

    // 9. Second peak  130 - 150 seg : All 22 types - the grand culmination
    burst( & e, 130, 150, 0.12, 0.4, {
        .Drone, .Shimmer, .Bass, .Resonant, .Dust, .Bell, .Pad,
        .Choir, .Rain, .Thunder, .Wind, .Crystal, .Whale, .Glitch,
        .Meteor, .Swarm, .Ocean, .Pulse_Engine, .Ethereal, .Magma,
        .Aurora, .Fracture,
    	} )
    burst( & e, 135, 148, 0.3, 0.8, { .Thunder, .Meteor, .Fracture, .Glitch } )
    burst( & e, 138, 148, 0.5, 1.5, { .Choir, .Ethereal, .Aurora } )

    // 10. Dissolution   145 - 160 seg : Thinning, textures dissolve
    burst( & e, 145, 160, 1.0, 3.0, { .Drone, .Pad, .Aurora, .Ethereal } )
    burst( & e, 148, 158, 0.5, 1.5, { .Dust, .Shimmer }, 0.4 )
    burst( & e, 150, 160, 2.0, 5.0, { .Whale, .Ocean } )

    // 11. Afterglow   155 - 172 seg : Sparse beauty - solo voices
    burst( & e, 155, 172, 2.0, 5.0, { .Drone, .Pad } )
    burst( & e, 158, 170, 1.5, 4.0, { .Bell, .Crystal }, 0.4 )
    burst( & e, 160, 172, 3.0, 7.0, { .Whale, .Aurora } )
    burst( & e, 162, 170, 1.0, 3.0, { .Dust }, 0.2 )

    // 12. Silence   168 - 180 seg : Final fading tones
    burst( & e, 168, 175, 3.0, 6.0, { .Drone, .Ocean } )
    burst( & e, 170, 176, 2.0, 4.0, { .Dust }, 0.2 )

    // One final whale call
    append( & e, Spawn_Event{ 171, .Whale } )

    // Sort events by time
    slice.sort_by( e[ : ], proc( a : Spawn_Event, b : Spawn_Event ) -> bool { return a.time < b.time } )

    return composition_name, e
}
