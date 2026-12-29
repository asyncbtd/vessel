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

module entity

fn test_released_index_gets_new_generation() {
	mut p := Pool{}
	old := p.acquire()
	p.release(old)
	fresh := p.acquire()
	assert fresh.index == old.index
	assert fresh.id() != old.id()
	assert !p.is_alive(old)
	assert p.is_alive(fresh)
	assert p.alive == 1
}

fn test_exhausted_generation_retires_index() {
	mut p := Pool{}
	first := p.acquire()
	p.slots[first.index].generation = max_u32
	last := Entity{
		index:      first.index
		generation: max_u32
	}
	assert p.is_alive(last)
	p.release(last)
	assert p.acquire().index != first.index
}
