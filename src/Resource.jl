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
A sharable resource with a fixed number of allocatable units. The queue
maintains a list of processes waiting for the resource.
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

Request a unit of the resource. If a unit of the resource is not available, then
queue the request.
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

Release a unit of the resource. If there are process queued for the resource,
then allocate a unit of the resource to the longest waiting process. Note that
this works for unit allocations.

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

Wrap the body in a request / release pair for the resource.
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
