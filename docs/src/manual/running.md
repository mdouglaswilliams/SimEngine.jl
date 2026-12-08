# Running a simulation

## Simulations

[`@simulation`](@ref) runs its body in a new [`Simulation`](@ref), with the
clock at 0 and nothing scheduled, and returns the body's value. Everything a
model does, from scheduling to reading [`current_time`](@ref), happens inside
one:

```@example running
using SimEngine

@event hello() begin
    println(current_time(), ": hello")
end

result = @simulation begin
    @schedule at 2.0 hello()
    start_simulation()
    current_time()
end
nothing # hide
```

The body's value, here the time the run ended, is returned:

```@example running
result
```

Simulations can be nested, and each has its own clock. If the body throws, the
error is rethrown as a `TaskFailedException` that wraps it.

[`start_simulation`](@ref) runs everything scheduled, in time order, until
nothing is left or the simulation is stopped. It can be called again in the
same simulation, after scheduling more, to carry on from where the clock is.

An error in an event or a process stops the run and is rethrown; an error in
a process comes as a [`SimEngine.ProcessError`](@ref SimEngine.ProcessError) that names
the process (see [Errors in a process](processes.md#Errors-in-a-process)).
Calling `current_time` and the like outside a simulation throws an error that
says so.

## Stopping a simulation

[`stop_simulation`](@ref)`(status)` stops the simulation at once, from an event
or a process. The rest of that event or process doesn't run, and neither does
anything still scheduled. `start_simulation` returns the status, which is
`nothing` if you give none or if the run ends on its own:

```@example running
@event clock(i) begin
    println(current_time(), ": tick ", i)
    @schedule in 1.0 clock(i + 1)
end

@event deadline() begin
    println(current_time(), ": out of time")
    stop_simulation(false)
end

status = @simulation begin
    @schedule at 0.0 clock(1)
    @schedule at 2.5 deadline()
    start_simulation()
end
nothing # hide
```

```@example running
status
```

[`SimEngine.succeed`](@ref) and [`SimEngine.fail`](@ref) are short for
`stop_simulation(true)` and `stop_simulation(false)`. A process that stops the
simulation ends there.

A model that runs forever, like the `clock` above, needs something to stop it:
an event scheduled for the end time is the simplest way.

## Tracing

Turn on tracing with [`current_trace!`](@ref) to print every event as it runs
and every change in a process's state, with the time:

```@example running
@process worker() begin
    work(1.5)
end

@simulation begin
    current_trace!(true)
    @schedule at 0.0 worker()
    @schedule at 1.0 hello()
    start_simulation()
end
```

Tracing can produce a lot of output, so it's off by default.

## Repeatable runs

SimEngine uses no random numbers itself, so a model gives the same results
every run if it seeds the random number generator first, with
`Random.seed!(n)`. Things scheduled for the same time always run in the order
they were scheduled.
