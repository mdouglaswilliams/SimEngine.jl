# Licensed under the MIT License. See LICENSE.md file in the project root for
# full license information.

"""
    Event

Represents a discrete event in a simulation.

# Fields
- `name::String`: the name of the event (used in tracing)
- `proc::Function`: the function to be executed
"""
struct Event <: ActiveElement
    name::String
    proc::Function
end

"Prints the event name to the IO stream."
Base.show(io::IO, event::Event) =
    print(io, "Event $(event.name)")

"""
    _event_name(f, args, kwargs)

Build the trace name of an event, e.g. `"arrive(Bob, 3; priority=2)"`, from the
function name, a tuple of positional argument values, and a tuple of
`name => value` pairs for the keyword arguments.
"""
function _event_name(f::String, args::Tuple, kwargs::Tuple)
    pos = join(map(string, args), ", ")
    isempty(kwargs) && return string(f, "(", pos, ")")
    kws = join(map(((k, v),) -> string(k, "=", v), kwargs), ", ")
    return string(f, "(", pos, "; ", kws, ")")
end

"""
    _arg_value(arg)

Return the expression that yields an argument's value(s) inside the generated
function: the escaped name, splatted if the argument is a slurp (`xs...`).
"""
function _arg_value(arg)
    name, _, slurp, _ = splitarg(arg)
    isnothing(name) &&
        throw(ArgumentError("@event arguments must be named, given $arg"))
    return slurp ? :($(esc(name))...) : esc(name)
end

"""
    @event <sig> begin
        <body>
    end

Define a function with the specified signature that, when called, creates an
[`Event`](@ref) whose body is executed later by the simulation. The event's
name is the call with its argument values, e.g. `arrive(Bob, 3)`, and is used
in tracing.

Positional, typed, default, slurped (`xs...`) and keyword arguments are
supported. Signatures with `where` clauses or return-type annotations are not.

# Example
```julia
@event arrive(customer, n::Int; priority = 0) begin
    println("\$customer arrives")
end

e = arrive("Bob", 3)   # Event arrive(Bob, 3; priority=0)
e.proc()               # prints "Bob arrives"
```
"""
macro event(sig, body)
    @capture(sig, f_Symbol(xs__)) ||
        throw(ArgumentError("the first argument must be a call signature " *
                            "such as f(x, y), given $sig"))
    # Note: MacroTools' `begin exprs__ end` pattern also matches non-blocks
    Meta.isexpr(body, :block) ||
        throw(ArgumentError("the second argument must be a begin ... end " *
                            "block, given $body"))
    # Keyword arguments arrive in a single :parameters expression
    params = filter(x -> Meta.isexpr(x, :parameters), xs)
    positional = filter(x -> !Meta.isexpr(x, :parameters), xs)
    keywords = isempty(params) ? Any[] : only(params).args
    argvals = map(_arg_value, positional)
    kwvals = map(keywords) do kw
        name, _, slurp, _ = splitarg(kw)
        # A slurped kwargs collection already iterates as name => value pairs
        slurp ? :($(esc(name))...) : :($(QuoteNode(name)) => $(esc(name)))
    end
    fname = string(f)   # Computed once, at macro expansion time
    quote
        $(esc(sig)) =
            Event(_event_name($fname, ($(argvals...),), ($(kwvals...),)),
                  @thunk $(esc(body)))
    end
end
