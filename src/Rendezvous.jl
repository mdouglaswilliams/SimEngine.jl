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
    Message <: AbstractMessage

Represents a message being sent to a process.

# Fields
- `time::Float64` - the time the message was sent
- `caller::Process` - the process sending the message
- `name::Symbol` - the type of message being sent
- `args::Array{Any, 1}` - the arguments for the message
"""
struct Message <: AbstractMessage
    time::Float64
    caller::Process
    name::Symbol
    args::Array{Any, 1}
end

"""
    rendezvous(process::Process)

Check for interprocess communications rendezvous. Returns the message and
acceptor and a Boolean indicating whether a rendezvous will occur. The first
two returned values are nothing if the Boolean is false.
"""
function rendezvous(process::Process)
    for (i, message) in enumerate(process.queue)
        for acceptor in process.acceptors
            if acceptor.name == message.name
                deleteat!(process.queue, i)
                return (message, acceptor, true)
            end
        end
    end
    return (nothing, nothing, false)
end

"""
    _accept(process::Process, name::Symbol)

Wait until `process` receives a message called `name`, then reschedule its
sender with a `nothing` response and return the sender. Used by the
[`@accept`](@ref) form without a body.
"""
function _accept(process::Process, name::Symbol)
    # A new array each time, so processes never share their acceptors
    process.acceptors = [Acceptor(name, nothing)]
    while true
        message, _, accepted = rendezvous(process)
        if accepted
            message.caller.response = nothing
            @schedule immediate message.caller
            return message.caller
        end
        yieldto(control_task())
    end
end

"""
    @accept <caller> <signature>

Accept a message from `caller` with the given `signature`, which has no
arguments, e.g. `@accept caller ping()`. The sender receives `nothing` as its
response.

`caller` is set, in the enclosing scope, to the process instance that sent the
message, and is also the value of the `@accept` expression.
"""
macro accept(caller::Symbol, sig)
    @capture(sig, f_Symbol()) ||
        throw(ArgumentError("@accept: the second argument must be a " *
                            "signature with no arguments, such as ping(), " *
                            "given $sig"))
    return :($(esc(caller)) = _accept(current_process(), $(QuoteNode(f))))
end

"""
    @accept <caller> <signature> begin
        <body>
    end

Accept a message from `caller` with the given `signature`.

The `caller` will be bound to the process instance that sent the message.

The `signature` is <name>(<arg>...) where `name` is the name associated with
the message and the `arg`s are bound to the corresponding values in the
message.
"""
macro accept(caller::Symbol, sig, body)
    @capture(sig, f_Symbol(xs__)) ||
        throw(ArgumentError("second argument must be a signature, " *
                            "given $sig"))
    name = QuoteNode(f)
    args = Expr(:tuple, caller, xs...)
    proc = Expr(:->, args, body)
    quote
        let acceptors = [Acceptor($name, $(esc(proc)))]
            current_process().acceptors = acceptors
        end
        while true
            message, acceptor, accepted = rendezvous(current_process())
            if accepted
                if !isnothing(acceptor.proc)
                    message.caller.response = acceptor.proc(message.args...)
                else
                    message.caller.response = nothing
                end
                @schedule immediate message.caller
                break
            else
                yieldto(control_task())
            end
        end
    end
end

"""
    @send <callee> <name>(<arg>...)

Send the message `name(args...)` from the current process to the process
`callee`, and wait until `callee` accepts it with [`@accept`](@ref). Returns
the response: the value of the `@accept` body, or `nothing` for an `@accept`
without a body. Must be called within a process.
"""
macro send(callee, sig)
    if !(isa(callee, Symbol) ||
         isa(callee, Expr))
        throw(ArgumentError("first argument must be a symbol or expression, " *
                            "given $callee"))
    end
    if !(isa(sig, Expr) &&
             sig.head === :call &&
             length(sig.args) > 0 &&
             isa(sig.args[1], Symbol))
        throw(ArgumentError("second argument must be a signature, " *
                            "given $sig"))
    end
    name = QuoteNode(sig.args[1])
    quote
        if isnothing(current_process())
            error("@send must be called within a process")
        end
        let callee_process = $(esc(callee)),
            message = Message(current_time(),
                              current_process(),
                              $name,
                              [current_process(), $(esc.(sig.args[2:end])...)])
            push!(callee_process.queue, message)
            process_state!(current_process(), :delayed)
            @schedule immediate callee_process
            yieldto(control_task())
            current_process().response
        end
    end
end
