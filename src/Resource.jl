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

# Resources
# This is a simple resource implementation that only allows unit allocations
# and deallocations.

"A (unit) allocation of the resource to a process."
struct Allocation
    time::Float64
    process::Process
end

"""
    Resource(units::Int, name = "resource")
    Resource(name = "resource")

A resource with a fixed number of units, such as tellers in a bank, that
processes take one at a time with [`request`](@ref) or
[`@with_resource`](@ref) and give back with [`release`](@ref). Without
`units`, the resource is unlimited and never makes a process wait. `units`
must be at least 1.

Processes waiting for a unit are served in the order they asked. The resource
keeps its statistics in [`Variable`](@ref)s:

- `available`: the units free, weighted by time;
- `allocated`: the units in use, weighted by time, with a history;
- `queue_length`: the processes waiting, weighted by time, with a history;
- `wait`: one waiting time per request, with a history.

An unlimited resource keeps statistics and a history for `allocated` only.
"""
mutable struct Resource
    name::String
    units::Int64
    available::Variable{Int64}
    allocated::Variable{Int64}
    queue_length::Variable{Int64}
    queue::Array{Allocation,1}
    wait::Variable{Float64}
    function Resource(units::Int64, name::String = "resource")
        units >= 1 ||
            throw(ArgumentError("a resource needs at least 1 unit, got $units; " *
                                "use Resource(name) for an unlimited one"))
        new(name,
            units,
            Variable{Int64}(units),
            Variable{Int64}(0, history=true),
            Variable{Int64}(0, history=true),
            Array{Allocation,1}(undef, 0),
            Variable{Float64}(data=:tally, history=true))
    end
    function Resource(name::String = "resource")
        new(name,
            typemax(Int64),
            Variable{Int64}(typemax(Int64), data=:none),
            Variable{Int64}(0, history=true),
            Variable{Int64}(0, data=:none),
            Array{Allocation,1}(undef, 0),
            Variable{Float64}(data=:none))
    end
end

Base.show(io::IO, res::Resource) =
    print(io, "Resource $(res.name)")

"Allocate a unit of the resource to a process."
function allocate(resource::Resource, process::Process)
    if current_trace()
        @printf("%9.3f: %s acquired %s\n", current_time(),
                process, resource)
    end
    if resource.available.value < typemax(Int64)
        decrement!(resource.available, 1)
    end
    increment!(resource.allocated, 1)
end

"""
Deallocate a unit of the resource. `releaser` is the process or event that
released it (shown in the trace), or `nothing`.
"""
function deallocate(resource::Resource,
                    releaser::Union{ActiveElement, Nothing})
    if current_trace()
        @printf("%9.3f: %s released %s\n", current_time(),
                releaser, resource)
    end
    if resource.available.value < typemax(Int64)
        increment!(resource.available, 1)
    end
    decrement!(resource.allocated, 1)
end

"""
    request(resource::Resource)

Take a unit of the resource for the current process. If no unit is free, the
process waits in the resource's queue until [`release`](@ref) hands it one.
Each request records its waiting time, which may be zero, in `resource.wait`.
Call it from a process only.
"""
function request(resource::Resource)
    process = current_process()
    isnothing(process) &&
        error("request must be called within a process")
    if resource.available.value > 0
        allocate(resource, process)
        resource.wait.value = 0.0
    else
        process_state!(current_simulation.notice.element, :delayed)
        push!(resource.queue, Allocation(current_time(), process))
        increment!(resource.queue_length, 1)
        yieldto(current_simulation.control_task)
    end
end

"""
    release(resource::Resource)

Give back a unit of the resource. If processes are waiting for it, the unit
goes to the one that has waited longest, which continues now.

It can be called from a process or an event. Throws an `ArgumentError` if no
units of the resource are allocated.
"""
function release(resource::Resource)
    resource.allocated.value > 0 ||
        throw(ArgumentError("$resource has no allocated units to release"))
    notice = current_notice()
    deallocate(resource, isnothing(notice) ? nothing : notice.element)
    if length(resource.queue) > 0
        queued = popfirst!(resource.queue)
        # Record every wait, including zero waits, as request does
        resource.wait.value = current_time() - queued.time
        decrement!(resource.queue_length, 1)
        allocate(resource, queued.process)
        @schedule now queued.process
    end
end

"""
    @with_resource resource begin
        body
    end

Take a unit of `resource` with [`request`](@ref), waiting if none is free, run
the body, and give the unit back with [`release`](@ref), even if the body
throws. Use it in a process.

# Example
```julia
@process customer(tellers) begin
    @with_resource tellers begin
        work(5.0)                    # served by a teller for 5 time units
    end
end
```
"""
macro with_resource(resource, body)
    quote
        request($(esc(resource)))
        try
            $(esc(body))
        finally
            release($(esc(resource)))
        end
    end
end
