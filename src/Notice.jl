# Licensed under the MIT License. See LICENSE.md file in the project root for
# full license information.

"Source of insertion numbers for notices; see [`Notice`](@ref)."
const NOTICE_COUNTER = Threads.Atomic{UInt64}(0)

"Return the next insertion number for a [`Notice`](@ref)."
_next_seq() = Threads.atomic_add!(NOTICE_COUNTER, UInt64(1)) + UInt64(1)

"""
    Notice

Represents the execution of an event at some (simulated) future time. Note that
an event may be an active element: Event, Activity, or Process.

Notices are ordered by `time`, and notices with the same `time` are ordered by
`seq`, so ties run first in, first out and runs are repeatable.

# Fields
- `time::Float64`: the (simulated) time for the event to be executed
- `element::Union{ActiveElement, Nothing}`: the ActiveElement to be executed or
      nothing (as a placeholder)
- `seq::UInt64`: the insertion number, which breaks ties between notices with
      the same `time`. It is reassigned each time the notice is put on the
      future event list, so ties run in the order they were scheduled.

We need to check if nothing is ever an actual value that is used.

# Constructors
- `Notice(time, element)`: assigns the next insertion number automatically.
- `Notice(time, element, seq)`: uses the given insertion number.
"""
mutable struct Notice
    time::Float64
    element::Union{ActiveElement, Nothing}
    seq::UInt64
end

Notice(time::Real, element::Union{ActiveElement, Nothing}) =
    Notice(time, element, _next_seq())

"""
Order notices by time, then by insertion number, so `sort` and heaps put the
earliest notice first and break ties first in, first out.
"""
Base.isless(notice_1::Notice, notice_2::Notice) =
    isless((notice_1.time, notice_1.seq), (notice_2.time, notice_2.seq))

"Ascending order function for event lists, consistent with `isless`."
islessorequal(notice_1::Notice, notice_2::Notice) = !(notice_2 < notice_1)
