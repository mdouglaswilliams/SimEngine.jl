module SimEngine

using MacroTools: @capture, splitarg
using Printf: @printf

export version
export Event, @event

"""
    @thunk ex

Return a thunk (i.e., a function with no arguments) that executes the expression
when called. This is (currently) only used by the @event macro but may be useful
elsewhere in the future. So, we have it here at the top-level.
"""
macro thunk(ex)
    :(() -> $(esc(ex)))
end

# Abstract data type declarations

abstract type ActiveElement end
abstract type AbstractMessage end

include("Notice.jl")

# Include the active elements

include("Event.jl")
include("Activity.jl")
include("Process.jl")

# Include the simulation framework

include("Simulation.jl")

"""
    version()

Return the version of SimEngine as a `VersionNumber`.
"""
version() = pkgversion(@__MODULE__)

end # module SimEngine
