package world

MAX_ENTITIES :: 10_000

EntityID :: distinct u32

Registry :: struct {
	entities: []EntityID,
}
