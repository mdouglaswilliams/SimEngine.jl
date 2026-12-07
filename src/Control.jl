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

"""
    event_schedule(notice::Notice, event_list::Array{Notice, 1})

Add a notice to the given event list. This routine keeps the event list in
sorted (ascending) order. The notice gets a new insertion number, so notices
with the same time run in the order they were scheduled, even when a notice
(such as a process's) is scheduled more than once.
"""
function event_schedule(notice::Notice, event_list::Array{Notice, 1})
    notice.seq = _next_seq()
    index = searchsortedfirst(event_list, notice, lt=islessorequal)
    insert!(event_list, index, notice)
    return notice.element
end

"""
    _check_schedulable(sim::Simulation, element)

Throw an `ArgumentError` if `element` is a process that can't be scheduled: one
that has terminated, whose task can't run again, or one that is already on one
of the simulation's event lists. Events can always be scheduled.
"""
function _check_schedulable(sim::Simulation, process::Process)
    process.state === :terminated &&
        throw(ArgumentError("$process has terminated, so it can't be scheduled again"))
    process.scheduled_in === sim &&
        throw(ArgumentError("$process is already scheduled"))
    return nothing
end
_check_schedulable(::Simulation, _) = nothing     # events can be scheduled freely

# Keep each process's scheduled_in up to date as its notice goes on or comes
# off an event list of `sim` (nothing when it comes off). Events need nothing.
_listed!(process::Process, sim) = (process.scheduled_in = sim; nothing)
_listed!(_, _) = nothing

"""
    schedule(notice::Notice)
    schedule(sim::Simulation, notice::Notice)

Schedule the notice on the future event list for the specified simulation,
which defaults to the current simulation.
"""
schedule(notice::Notice) = schedule(current_simulation, notice)
function schedule(sim::Simulation, notice::Notice)
    _check_schedulable(sim, notice.element)
    notice.time >= sim.time ||
        error("event time ($(notice.time)) less than simulation time ($(sim.time))")
    _listed!(notice.element, sim)
    event_schedule(notice, sim.future_event_list)
end

"""
    schedule_now(notice::Notice)
    schedule_now(sim::Simulation, notice::Notice)

Schedule the notice on the now event list for the specified simulation, which
defaults to the current simulation. The notice is added at the end of the list.
"""
schedule_now(notice::Notice) = schedule_now(current_simulation, notice)
function schedule_now(sim::Simulation, notice::Notice)
    _check_schedulable(sim, notice.element)
    notice.time = sim.time
    _listed!(notice.element, sim)
    push!(sim.now_event_list, notice)
    return notice.element
end

"""
    schedule_immediate(notice::Notice)
    schedule_immediate(sim::Simulation, notice::Notice)

Schedule the notice on the now event list for the specified simulation, which
defaults to the current simulation. The notice is added at the beginning of the
list.
"""
schedule_immediate(notice::Notice) = schedule_immediate(current_simulation, notice)
function schedule_immediate(sim::Simulation, notice::Notice)
    _check_schedulable(sim, notice.element)
    notice.time = sim.time
    _listed!(notice.element, sim)
    pushfirst!(sim.now_event_list, notice)
    return notice.element
end

"""
    @schedule now <expr>
    @schedule immediate <expr>

Schedule an event or process, the value of `expr`, to run at the current time.
`now` runs it after everything already due now, and `immediate` runs it before
them. See `@schedule at` below for the order of ties.

Scheduling a process that has suspended itself (see [`suspend`](@ref)) wakes
it.
"""
macro schedule(sym::Symbol, expr)
    if sym === :now
        return quote
            let element = $(esc(expr))
                if isa(element, Process)
                    schedule_now(element.notice)
                else
                    schedule_now(Notice(current_time(), element))
                end
            end
        end
    end
    if sym === :immediate
        return quote
            let element = $(esc(expr))
                if isa(element, Process)
                    schedule_immediate(element.notice)
                else
                    schedule_immediate(Notice(current_time(), element))
                end
            end
        end
    end
    throw(ArgumentError("Expected 'now' or 'immediate' as @argument keyword, given: $sym"))
end

"""
    @schedule at <time> <expr>
    @schedule in <delta> <expr>

Schedule an event or process, the value of `expr`, to run at time `time`, or
`delta` time units from now. The time can't be earlier than the current time.
Things scheduled for the same time run in the order they were scheduled.

Calling an event or process function, such as `arrive("Ann")`, only creates
the event or process; `@schedule` decides when it runs.

# Example
```julia
@simulation begin
    @schedule at 1.0 arrive("Ann")   # at time 1.0
    @schedule in 2.5 arrive("Bob")   # at time 2.5, 2.5 from now
    start_simulation()
end
```
"""
macro schedule(sym::Symbol, arg, expr)
    if sym === :at
        return quote
            let element = $(esc(expr))
                if isa(element, Process)
                    # Check before changing the notice, which may be on a list
                    _check_schedulable(current_simulation, element)
                    element.notice.time = $(esc(arg))
                    schedule(element.notice)
                else
                    schedule(Notice($(esc(arg)), element))
                end
            end
        end
    end
    if sym === :in
         return quote
            let element = $(esc(expr))
                if isa(element, Process)
                    # Check before changing the notice, which may be on a list
                    _check_schedulable(current_simulation, element)
                    element.notice.time = current_time() + $(esc(arg))
                    schedule(element.notice)
                else
                    schedule(Notice(current_time() + $(esc(arg)), element))
                end
            end
        end
    end
    throw(ArgumentError("Expected 'at' or 'in' as @argument keyword, given: $sym"))
end

# Simulation control routines

"Let `delay` time units pass in the current process: the shared part of
[`work`](@ref), [`hold`](@ref) and `SimEngine.wait`."
function wait_or_work(delay::Real)
    if isnothing(current_process())
        error("work, hold and wait must be called within a process")
    end
    delay >= 0 ||
        throw(ArgumentError("work, hold and wait need a delay of 0 or more, " *
                            "got $delay"))
    process_state!(current_process(), :working)
    @schedule in delay current_process()
    yieldto(control_task())
end

"""
    work(delay::Real)

Let `delay` time units pass in the current process: the process stops here,
other events and processes run, and it continues at `current_time() + delay`.
`delay` can't be negative. Call it from a process only. Another event or
process can take the process off the clock with [`interrupt`](@ref).

[`hold`](@ref) does the same, for when the process is waiting rather than
working.
"""
work(delay::Real) = wait_or_work(delay)

"""
    hold(delay::Real)

The same as [`work`](@ref), for when the process is waiting rather than
working, for example a customer browsing or a machine cooling down. The name
comes from Simula, where `hold` lets simulated time pass in a process.
"""
hold(delay::Real) = wait_or_work(delay)

"""
    SimEngine.wait(delay::Real)

Another name for [`hold`](@ref). It isn't exported, because `Base` exports a
different `wait`; extending that one would change it for every package.
"""
wait(delay::Real) = wait_or_work(delay)

"""
    StopSimulation <: Exception

Thrown by [`stop_simulation`](@ref), [`succeed`](@ref) and [`fail`](@ref) to
stop the main loop of the current simulation at once. `status` is the value
[`start_simulation`](@ref) returns.
"""
struct StopSimulation <: Exception
    status::Union{Nothing, Bool}
end

"Record a stop of the current simulation with the given status."
function _stopped!(e::StopSimulation)
    current_simulation.status = e.status
    current_simulation.running = false
    return nothing
end

"""
    start_simulation()

This is the main simulation loop. It runs events and processes in time order
until there are none left or the simulation is stopped, and returns the status
given to [`stop_simulation`](@ref), or `nothing`.
"""
function start_simulation()
    current_simulation.status = nothing
    current_simulation.running = true
    while current_simulation.running
        # Check now event list
        if !isempty(current_simulation.now_event_list)
            current_simulation.notice =
                popfirst!(current_simulation.now_event_list)
        # Check future event list
        elseif !isempty(current_simulation.future_event_list)
            current_simulation.notice =
                popfirst!(current_simulation.future_event_list)
        # Otherwise, there are no more events
        else
            break
        end
        _listed!(current_simulation.notice.element, nothing)   # off the list
        # Update the simulation time
        current_simulation.time =
            current_simulation.notice.time
        # If it is a simple event, execute the event
        if isa(current_notice().element, Event)
            if current_trace()
                @printf( "%9.3f: %s\n", current_time(),
                         current_notice().element)
            end
            try
                current_notice().element.proc()
            catch e
                e isa StopSimulation || rethrow()
                _stopped!(e)
            end
        # If it is process, yield to that process's task (a process that stops
        # the simulation records the stop itself; see @process)
        elseif isa(current_notice().element, Process)
            current_simulation.process =
                current_simulation.notice.element
            # A terminated process's task is parked for good in its finally
            # block, and switching to it would never return, so fail instead
            current_process().state === :terminated &&
                error("$(current_process()) has terminated, so it can't run again")
            process_state!(current_process(), :active)
            yieldto(current_simulation.process.task)
        else
            error("Event is not an Event or Process")
        end
        current_simulation.notice = nothing
        current_simulation.process = nothing
    end
    current_simulation.running = false
    return current_simulation.status
end

"""
    stop_simulation(status = nothing)

Stop the current simulation at once, from an event or a process: the rest of
the event or process body doesn't run, and [`start_simulation`](@ref) returns
`status`. A process that stops the simulation is terminated.
"""
stop_simulation(status::Union{Nothing, Bool} = nothing) =
    throw(StopSimulation(status))

"Stop the current simulation with status `true`, to indicate success."
succeed() = stop_simulation(true)

"Stop the current simulation with status `false`, to indicate failure."
fail() = stop_simulation(false)

# Advanced process control

"""
    suspend()

Stop the current process until something else schedules it again, for
example an event that runs `@schedule now p`. Call it from a process only.
"""
function suspend()
    process_state!(current_process(), :suspended)
    yieldto(control_task())
end

"""
    interrupt(process::Process)

Interrupt the execution of a waiting process: remove its notice from the future
event list and return the notice, with its `time` set to the time remaining.
Pass the notice to [`resume`](@ref) to continue the process later.
"""
function interrupt(process::Process)
    ndx = findfirst(notice -> notice.element === process,
                    current_simulation.future_event_list)
    isnothing(ndx) &&
        throw(ArgumentError("$process is not waiting on the future event " *
                            "list, so it can't be interrupted"))
    notice = current_simulation.future_event_list[ndx]
    deleteat!(current_simulation.future_event_list, ndx)
    _listed!(process, nothing)
    notice.time -= current_time()
    process_state!(process, :interrupted)
    return notice
end

"""
    resume(process::Process, notice::Notice)

Resume the execution of a suspended or interrupted process. `notice.time` is
the time remaining, as [`interrupt`](@ref) leaves it, so the process continues
that long after the current time.
"""
function resume(process::Process, notice::Notice)
    process_state!(process, :working)
    notice.time += current_time()
    schedule(notice)
end
