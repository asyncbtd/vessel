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

module storage

// Kind selects how the values of a component are stored.
pub enum Kind {
	table
	sparse
}

// Store keeps the storage kind of a component and the set for its sparse values.
pub struct Store {
pub:
	kind Kind
pub mut:
	set &SparseSet
}

// new_store creates the store for components of type T.
pub fn new_store[T](kind Kind) Store {
	return Store{
		kind: kind
		set:  &SparseSet{
			column: new_column[T]()
		}
	}
}

// new_raw_store creates the store for a runtime component of the given byte size.
pub fn new_raw_store(size int, kind Kind) Store {
	return Store{
		kind: kind
		set:  &SparseSet{
			column: new_raw_column(size)
		}
	}
}
