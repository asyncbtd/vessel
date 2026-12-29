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

struct Body {
	mass int
}

struct DebugClock {
	dt f32
}

fn test_stats_count_tables_and_query_matches() {
	$if inspect ? {
		mut w := new_world()
		hero := w.spawn()
		foe := w.spawn()
		w.add(hero, Body{ mass: 2 })!
		w.add(foe, Body{ mass: 5 })!
		w.insert_resource(DebugClock{ dt: 0.16 })
		stats := w.stats()
		assert stats.entities == 2
		assert stats.resources == 1
		assert stats.tables >= 2
		assert stats.archetypes >= 2
		assert stats.components >= 1
		tables := w.table_stats()
		mut bodies := 0
		for table in tables {
			bodies += table.entities
		}
		assert bodies == stats.entities + stats.resources
		query := w.query().with[Body]()
		assert query.count() == 2
		qstats := query.stats()
		assert qstats.matched == 2
		assert qstats.tables >= 1
		assert w.stats().queries >= 1
	}
}

fn test_dump_lists_names_components_and_docs() {
	$if inspect ? {
		mut w := new_world()
		hero := w.spawn()
		w.set_name(hero, 'hero')!
		w.set_doc(hero, 'player avatar')!
		w.add(hero, Body{ mass: 2 })!
		text := w.dump()
		assert text.contains('hero')
		assert text.contains('player avatar')
		assert text.contains('Body')
		assert w.get_doc(hero)? == 'player avatar'
		assert w.despawn(hero)
		assert w.get_doc(hero) == none
	}
}
