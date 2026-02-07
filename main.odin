// Particle Synthesis Engine in Odin
//
// Description :
// This allows you to generate granular soundscapes in Odin in a very simple way.
// New compositions can be made in the compositions.odin file.

package main

import "core:fmt"
import "core:math"

import pse "./particle_synthesis_engine"

main :: proc ( ) {

	fmt.printfln( "\nBegin Particle Synthesis generator...\n\n" )

    fmt.printfln("Particle Synthesis Engine\n")
    fmt.printfln("22 Particle Types - 16 Waveforms\n")
    fmt.printfln("Granular Soundscape Generator in Odin\n")

/*
    composition := pse.build_schedule_composition_all_22_particle_types_000
    output_filename :: "all_22_particle_types_000.wav"
	pse.start_soundscape_generation( composition, output_filename )
*/

	composition := pse.build_schedule_composition_other_worlds_001
    output_filename :: "other_worlds_001.wav"
    pse.start_soundscape_generation( composition, output_filename )


	fmt.printfln( "\n\n...end Particle Synthesis generator.\n" )
}
