# Processes

## Defining a process

A process runs over simulated time. Define one with [`@process`](@ref), which,
like [`@event`](@ref), defines a function. Calling it creates a
[`Process`](@ref), and [`@schedule`](@ref) starts it. In the body,
[`work`](@ref)`(dt)` lets `dt` time units pass before the next line runs, while
other events and processes carry on. [`hold`](@ref)`(dt)` does the same, and
reads better when the process is waiting rather than working, such as a
customer browsing. Here two jobs work at the same time:

```@example processes
using SimEngine

@process job(name, d) begin
    println(current_time(), ": ", name, " starts")
    work(d)
    println(current_time(), ": ", name, " finishes")
end

@simulation begin
    @schedule at 0.0 job("A", 3.0)
    @schedule at 1.0 job("B", 1.0)
    start_simulation()
end
```

A process can schedule events and other processes, and loop for as long as it
likes. This one creates a customer every 2 time units:

```@example processes
@process customer(i) begin
    println(current_time(), ": customer ", i, " arrives")
end

@process generator(n) begin
    for i in 1:n
        @schedule now customer(i)
        work(2.0)
    end
end

@simulation begin
    @schedule at 0.0 generator(3)
    start_simulation()
end
```

## Process states

A process is always in one of these states, which [tracing](running.md#Tracing)
shows as they change:

| State | Meaning |
|---|---|
| `:created` | created, not yet started |
| `:active` | running |
| `:working` | in [`work`](@ref), or resumed and on the clock again |
| `:delayed` | waiting for a [resource](resources.md) |
| `:interrupted` | taken off the clock by [`interrupt`](@ref) |
| `:suspended` | stopped itself with [`suspend`](@ref) |
| `:terminated` | finished |

## Interrupting and resuming

Another event or process can take a working process off the clock:

- `notice = interrupt(p)` stops `p` and returns a notice whose `time` is the
  time `p` still had left to work.
- `resume(p, notice)` puts `p` back on the clock, to finish `notice.time` from
  now. You can change `notice.time` first, for example when the process speeds
  up or slows down.

```@example processes
@process long_job() begin
    work(10.0)
    println(current_time(), ": done")
end

@event pause(p) begin
    notice = interrupt(p)
    println(current_time(), ": paused with ", notice.time, " left")
    @schedule in 3.0 restart(p, notice)
end

@event restart(p, notice) begin
    println(current_time(), ": restarted")
    resume(p, notice)
end

@simulation begin
    p = long_job()
    @schedule at 0.0 p
    @schedule at 4.0 pause(p)
    start_simulation()
end
```

The [harbor example](../examples.md) uses this to model ships sharing cranes:
a second ship arriving doubles the time the first has left.

A process waiting for a [resource](resources.md) can be interrupted too. It is
taken out of the resource's queue, and the notice's `time` is 0. Resumed, it
asks for the resource again, at the back of the queue. A process that is never
resumed has simply left, like a customer who gives up waiting.

## Suspending

[`suspend`](@ref) stops a process until something else schedules it again, for
example with `@schedule now p`:

```@example processes
@process waiter() begin
    println(current_time(), ": waiting")
    suspend()
    println(current_time(), ": woken")
end

@event wake(p) begin
    @schedule now p
end

@simulation begin
    p = waiter()
    @schedule at 0.0 p
    @schedule at 5.0 wake(p)
    start_simulation()
end
```

## Errors in a process

If an error escapes a process, the process ends and the simulation stops.
[`start_simulation`](@ref) throws a [`SimEngine.ProcessError`](@ref SimEngine.ProcessError)
that names the process and the time, and wraps the original error and its
backtrace:

```@example processes
@process faulty() begin
    work(2.0)
    error("out of stock")
end

try
    @simulation begin
        @schedule at 0.0 faulty()
        start_simulation()
    end
catch err
    e = err.task.exception      # @simulation wraps it in a TaskFailedException
    println(typeof(e), ": ", e.process.name, " failed at ", e.time)
    println("  ", e.exception)
end
nothing # hide
```

Its `process`, `time` and `exception` fields are the process, the time and
the original error; printed in full, it shows the original backtrace too. To
let a model carry on after an error, catch it inside the process.
