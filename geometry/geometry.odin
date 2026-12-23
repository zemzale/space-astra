package geometry

// Little-endian GPU-ready format shared by the packer and both game targets.
Vertex :: struct {p,c,normal_u,eye_v:[4]f32}
Material :: enum { Unlit=1, Alloy, Foil, Cell, Chrome, Polymer, Ceramic, Lens, Suit }
Part :: enum {Tool, Power, Glove, Fingers, Bus, Array, Station, Board, Bolt, Socket, Clamp, Sleeve, Watch, Leg, Boot, Hatch}
Range :: struct {first, count: u32}
Header :: struct {
    magic: [4]byte,
    vertex_bytes, index_bytes: u32,
    ranges: [Part]Range,
}
MAGIC :: [4]byte{'E','V','A',2}
