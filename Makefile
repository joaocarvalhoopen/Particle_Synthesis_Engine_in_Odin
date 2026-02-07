all:
	odin build . -o:speed -out:particle_synthesis.exe -microarch:native

clean:
	rm -f particle_synthesis.exe particle_soundscape.wav

run:
	./particle_synthesis.exe
