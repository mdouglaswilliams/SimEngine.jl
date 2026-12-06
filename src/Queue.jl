#  ____  _           _____             _               _ _   |  Julia Simulation Engine
# / ___|(_)_ __ ___ | ____|_ __   __ _(_)_ __   ___   (_) |  |
# \___ \| | '_ ` _ \|  _| | '_ \ / _` | | '_ \ / _ \  | | |  |  M. Douglas Williams
#  ___) | | | | | | | |___| | | | (_| | | | | |  __/_ | | |  |  and other contributors
# |____/|_|_| |_| |_|_____|_| |_|\__, |_|_| |_|\___(_)/ |_|  |
#                                |___/              |__/     |
#
# A hybrid discrete-event and continuous simulation engine and language in Julia.
#
# Licensed under the MIT License. See LICENSE.md file in the project root for full license
# information.

import Base: length, isempty, first, last

abstract type AbstractQueue{T<:Any} end

# Abstract Queue Operations

length(queue::AbstractQueue) = length(queue.data)
isempty(queue::AbstractQueue) = length(queue.data) == 0
first(queue::AbstractQueue) = queue.data[1]
last(queue::AbstractQueue) = queue.data[end]

"Add an item to the queue (the same as [`enqueue!`](@ref))."
add!(queue::AbstractQueue{T}, item::T) where {T<:Any} =
    enqueue!(queue, item)

"""
    remove!(queue, item)

Remove an item from anywhere in the queue. Throws an `ArgumentError`, leaving
the queue unchanged, if the item is not in the queue.
"""
function remove!(queue::AbstractQueue{T}, item::T) where {T<:Any}
    ndx = findfirst(x -> x === item, queue.data)
    isnothing(ndx) &&
        throw(ArgumentError("item $item is not in the queue"))
    deleteat!(queue.data, ndx)
    decrement!(queue.n, 1)
    return queue
end

# Queue (equivalent to a FifoQueue)

"""
    Queue{T<:Any} <: AbstractQueue{T}

    Queue()

A general queue (actually a deque).

# Fields
- `n::Variable{Int64}`: a variable containing the number of items in the queue
- `data::Vector{T}`: the array holding the queue
"""
mutable struct Queue{T<:Any} <: AbstractQueue{T}
    n::Variable{Int64}
    data::Vector{T}
    Queue{T}() where {T<:Any} =
        new(Variable{Int64}(0, history=true),
        Vector{T}(undef,0))
end

Queue() = Queue{Any}()

"Add an item to the queue."
function enqueue!(queue::Queue{T}, item::T) where {T<:Any}
    increment!(queue.n, 1)
    push!(queue.data, item)
end

"""
Remove an item from the queue. Throws an `ArgumentError`, leaving the queue
unchanged, if the queue is empty.
"""
function dequeue!(queue::Queue{T})::T where {T<:Any}
    item = popfirst!(queue.data)    # Throws first if the queue is empty
    decrement!(queue.n, 1)
    return item
end

"""
    FifoQueue{T<:Any} <: AbstractQueue{T}

    FifoQueue()

A first-in-first-out queue.

# Fields
- `n::Variable{Int64}`: a variable containing the number of items in the queue
- `data::Vector{T}`: the array holding the queue
"""
const FifoQueue = Queue

# LifoQueue

"""
    LifoQueue{T<:Any} <: AbstractQueue{T}

    LifoQueue()

A last-in-first-out queue (i.e., a stack).

# Fields
- `n::Variable{Int64}`: a variable containing the number of items in the queue
- `data::Vector{T}`: the array holding the queue
"""
mutable struct LifoQueue{T<:Any} <: AbstractQueue{T}
    n::Variable{Int64}
    data::Vector{T}
    LifoQueue{T}() where {T<:Any} =
        new(Variable{Int64}(0, history=true),
        Vector{T}(undef,0))
end

LifoQueue() = LifoQueue{Any}()

"Add an item to the queue."
function enqueue!(queue::LifoQueue{T}, item::T) where {T<:Any}
    increment!(queue.n, 1)
    push!(queue.data, item)
end

"""
Remove an item from the queue. Throws an `ArgumentError`, leaving the queue
unchanged, if the queue is empty.
"""
function dequeue!(queue::LifoQueue{T})::T where {T<:Any}
    item = pop!(queue.data)         # Throws first if the queue is empty
    decrement!(queue.n, 1)
    return item
end
