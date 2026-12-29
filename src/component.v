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

import storage

// Storage selects how the values of a component are stored.
pub type Storage = storage.Kind

// Component is an attribute that configures how a struct is stored as a component.
@[attribute: 'struct']
pub struct Component {
pub:
	storage Storage
}

// Bundle is an attribute that marks a struct as a set of embedded components.
@[attribute: 'struct']
pub struct Bundle {}

// Disabled hides the entity from queries that do not explicitly request it.
pub struct Disabled {}

fn (w &World) find_component[T]() int {
	return w.component_ids[type_key[T]()] or { storage.absent }
}

fn (mut w World) component_id[T]() int {
	id := w.find_component[T]()
	return if id == storage.absent { w.define_component[T]() } else { id }
}

fn (mut w World) define_component[T]() int {
	id := w.stores.len
	w.stores << storage.new_store[T](storage_of[T]())
	w.component_ids[type_key[T]()] = id
	return id
}

fn storage_of[T]() Storage {
	mut kind := Storage.table
	$for attr in T.attributes {
		$if attr is Component {
			kind = attr.storage
		}
	}
	return kind
}

fn type_key[T]() int {
	$if T !is $struct {
		$compile_error('components and resources must be structs')
	}
	return typeof[T]().idx
}
