// Copyright 2026 Timofey Brukhanchik
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

module vessel

// Stats is a snapshot of world size and storage layout.
pub struct Stats {
pub:
	entities   int
	resources  int
	components int
	tables     int
	archetypes int
	queries    int
}

// TableStats describes one archetype table.
pub struct TableStats {
pub:
	components []string
	entities   int
}

// QueryStats describes how many entities and tables a query matched.
pub struct QueryStats {
pub:
	matched int
	tables  int
}

// stats returns entity, table, component and cached query counts.
pub fn (w &World) stats() Stats {
	mut archetypes := 0
	for table in w.tables {
		if table.entities.len > 0 {
			archetypes++
		}
	}
	return Stats{
		entities:   w.len()
		resources:  w.resource_entities.len
		components: w.stores.len
		tables:     w.tables.len
		archetypes: archetypes
		queries:    w.plans.len
	}
}

// table_stats returns the component set and entity count of every table.
pub fn (w &World) table_stats() []TableStats {
	mut found := []TableStats{cap: w.tables.len}
	for table in w.tables {
		found << TableStats{
			components: w.component_labels(table.ids)
			entities:   table.entities.len
		}
	}
	return found
}

// dump returns a text snapshot of alive entities, names, docs and components.
pub fn (w &World) dump() string {
	stats := w.stats()
	mut lines := []string{}
	lines << 'tick: ${w.tick}'
	lines << 'entities: ${stats.entities}'
	lines << 'resources: ${stats.resources}'
	lines << 'tables: ${stats.tables}'
	lines << 'archetypes: ${stats.archetypes}'
	for table in w.tables {
		for e in table.entities {
			if w.has[Resource](e) {
				continue
			}
			lines << w.dump_entity(e)
		}
	}
	return lines.join('\n')
}

// stats returns the match count and the number of tables that contributed matches.
pub fn (q Query) stats() QueryStats {
	matched := q.entities()
	mut tables := map[int]bool{}
	world := q.world
	for e in matched {
		tables[world.pool.slot(e).table] = true
	}
	return QueryStats{
		matched: matched.len
		tables:  tables.len
	}
}

// set_doc stores a documentation string on the entity.
pub fn (mut w World) set_doc(e Entity, text string) ! {
	if !w.is_alive(e) {
		return error('cannot document entity ${e.id()}: entity is not alive')
	}
	if text == '' {
		return error('entity documentation must not be empty')
	}
	w.docs[e.id()] = text
}

// get_doc returns the documentation string of the entity.
pub fn (w &World) get_doc(e Entity) ?string {
	if !w.is_alive(e) {
		return none
	}
	return w.docs[e.id()] or { none }
}

fn (w &World) dump_entity(e Entity) string {
	name := w.get_name(e) or { '' }
	label := if name == '' { '#${e.id()}' } else { '#${e.id()} ${name}' }
	mut lines := []string{}
	lines << label
	if doc := w.get_doc(e) {
		lines << '  doc: ${doc}'
	}
	if parent := w.parent(e) {
		parent_name := w.get_name(parent) or { '#${parent.id()}' }
		lines << '  parent: ${parent_name}'
	}
	lines << '  components: ${w.component_labels(w.components_of(e)).join(', ')}'
	return lines.join('\n')
}

fn (w &World) component_labels(ids []int) []string {
	mut names := []string{cap: ids.len}
	for id in ids {
		names << w.component_label(id)
	}
	return names
}

fn (w &World) component_label(id int) string {
	if id >= 0 && id < w.component_names.len && w.component_names[id] != '' {
		return w.component_names[id]
	}
	return 'component_${id}'
}
