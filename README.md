# SimEngine

[![CI](https://github.com/mdouglaswilliams/SimEngine.jl/actions/workflows/CI.yml/badge.svg)](https://github.com/mdouglaswilliams/SimEngine.jl/actions/workflows/CI.yml)

SimEngine is a Julia package for discrete-event simulation. You describe a
model with **events** (things that happen at an instant) and **processes**
(entities with a life cycle, written as ordinary sequential code), schedule
them on a simulated clock, and let **resources** and **variables** collect
statistics such as queue lengths and waiting times as the simulation runs.

SimEngine is in early development: the API may change, and it is not yet in
the Julia General registry.

## Installation

SimEngine needs Julia 1.10 or later. Install it from GitHub:

```julia
julia> ]
pkg> add https://github.com/mdouglaswilliams/SimEngine.jl
```

## Quick start

An **event** runs its body at a scheduled time. `@schedule at t` schedules for
an absolute time, `@schedule in dt` for a time relative to now:

```julia
using SimEngine

@event arrive(name) begin
    println(current_time(), ": ", name, " arrives")
end

@simulation begin
    @schedule at 1.0 arrive("Ann")
    @schedule in 2.5 arrive("Bob")
    start_simulation()
end
```

```
1.0: Ann arrives
2.5: Bob arrives
```

`@simulation` runs its body in a fresh simulation and returns its value, and
`start_simulation()` runs events in time order until there are none left or
the simulation is stopped.

## Stopping a simulation

`stop_simulation(status)` stops the simulation at once, from an event or a
process: the rest of that event or process doesn't run, and neither does
anything still scheduled. `start_simulation()` returns the status, which is
`nothing` if you give none or the run ends on its own:

```julia
@event tick(i) begin
    println(current_time(), ": tick ", i)
    @schedule in 1.0 tick(i + 1)
end

@event deadline() begin
    println(current_time(), ": out of time")
    stop_simulation(false)
end

status = @simulation begin
    @schedule at 0.0 tick(1)
    @schedule at 2.5 deadline()
    start_simulation()
end
```

```
0.0: tick 1
1.0: tick 2
2.0: tick 3
2.5: out of time
```

Here `status` is `false`. `SimEngine.succeed()` and `SimEngine.fail()` are
short for `stop_simulation(true)` and `stop_simulation(false)`. A process that
stops the simulation is terminated.

## Processes and resources

A **process** is a function whose body runs over simulated time: `work(dt)`
lets `dt` time units pass. A **resource** has a fixed number of units;
`@with_resource` waits for a unit, runs its body, and releases the unit, with
waiting processes served in arrival order.

Here is a bank with two tellers and 100 customers:

```julia
using SimEngine
using Random
Random.seed!(42)

@process customer(i, tellers) begin
    @with_resource tellers begin
        work(2.0 + 8.0 * rand())          # service time: uniform on [2, 10)
    end
end

@process generator(n, tellers) begin
    for i in 1:n
        @schedule now customer(i, tellers)
        i < n && work(-4.0 * log(rand())) # time to next arrival: exponential, mean 4
    end
end

tellers = Resource(2, "tellers")
@simulation begin
    @schedule at 0.0 generator(100, tellers)
    start_simulation()
end

print_stats(tellers.wait; title = "Teller Queue Wait Time Statistics")
println("Mean queue length: ", tellers.queue_length.stats.mean)
```

```
Teller Queue Wait Time Statistics
     min = 0.0
     max = 13.682072874822325
       n = 100
    mean = 3.081037562281925
variance = 12.191376925548614
  stddev = 3.491615231601073
Mean queue length: 0.7471876611819555
```

Calling a process or event function, like `customer(i, tellers)`, only creates
it; `@schedule` decides when it runs. `@schedule now` runs it at the current
time, after anything already due now.

Inside a process you can also `suspend()` it. From elsewhere,
`notice = interrupt(process)` stops a working process, and
`resume(process, notice)` later continues it for the time it had left
(`notice.time`, which you can change first). `request(resource)` and
`release(resource)` are the pieces `@with_resource` is built from.

## Statistics

A `Variable` holds a value and keeps statistics, and optionally a history, of
it over time. Each `Resource` keeps its statistics in variables: `available`,
`allocated` and `queue_length` (time-weighted) and `wait` (one observation per
request).

```julia
in_bank = Variable(0)                # time-weighted statistics by default

@process visitor(d) begin
    increment!(in_bank, 1)
    work(d)
    decrement!(in_bank, 1)
end

@simulation begin
    @schedule at 0.0 visitor(4.0)
    @schedule at 1.0 visitor(1.0)
    start_simulation()
end

in_bank.stats.mean                   # 5 visitor-time-units over 4 time units
```

```
1.25
```

- `Variable(x)` is time-weighted (`data = :accumulate`, e.g. a queue length);
  `Variable(x; data = :tally)` records one observation per assignment (e.g.
  waiting times). Add `history = true` to keep every value.
- `v.stats.mean`, `.variance`, `.stddev`, `.min`, `.max` and `.n` read the
  statistics, also after the simulation has ended. `print_stats(v)` prints
  them.
- Set the value with `v.value = x`, `increment!(v, dx)` or
  `decrement!(v, dx)`.

## Plotting

`plot_history(v)` plots a variable's history: a step plot over time for
time-weighted data, a histogram for tallied data. It is provided by a package
extension, so SimEngine itself doesn't depend on Plots.jl. Load Plots to
enable it:

```julia
using SimEngine
using Plots

plot_history(tellers.queue_length; title = "Queue Length", file = "queue.png")
```

## Tracing

Turn on tracing to print each process state change with the time:

```julia
@process worker(name) begin
    work(1.5)
end

@simulation begin
    current_trace!(true)
    @schedule at 0.0 worker("A")
    start_simulation()
end
```

```
    0.000: Process worker(A) [active]
    0.000: Process worker(A) [working]
    1.500: Process worker(A) [active]
    1.500: Process worker(A) [terminated]
```

## API

| | |
|---|---|
| Modelling | `@event`, `@process`, `@schedule`, `@simulation`, `@with_resource`, `Event`, `Process`, `Simulation` |
| Running | `start_simulation`, `stop_simulation`, `current_time`, `current_trace`, `current_trace!` |
| Process control | `work`, `suspend`, `interrupt`, `resume` |
| Resources | `Resource`, `request`, `release` |
| Statistics | `Variable`, `increment!`, `decrement!`, `print_stats`, `plot_history` |
| Information | `greet` (prints a banner with the SimEngine and Julia versions) |

Everything else is reachable as `SimEngine.name` but may change. That includes
FIFO and LIFO queues (`SimEngine.Queue`, `SimEngine.LifoQueue`), which aren't
exported because their names clash with DataStructures.jl, and the
experimental message passing between processes (`SimEngine.@send`,
`SimEngine.@accept`), which isn't ready for use yet.

## Examples

| Example | What it shows |
|---|---|
| [Process-Based-Bank-Model.jl](examples/Process-Based-Bank-Model.jl) | The bank model above, with Distributions.jl for the random times and plots of the results |
| [Event-Based-Bank-Model.jl](examples/Event-Based-Bank-Model.jl) | The same bank written with events only: arrivals, services and departures, with tellers and a FIFO queue managed by hand |
| [Mixed-Bank-Model.jl](examples/Mixed-Bank-Model.jl) | The same bank with events for the arrivals and processes for the customers, who use a `Resource` for the tellers |
| [Harbor-Model.jl](examples/Harbor-Model.jl) | Ships sharing two cranes at a dock: a ship arriving or leaving interrupts the docked ship and resumes it with its remaining time doubled or halved |

The examples need Distributions and Plots, which you can add to a temporary
environment from the repository's root folder:

```julia
julia> ]
pkg> activate --temp
pkg> dev .
pkg> add Distributions Plots
julia> include("examples/Process-Based-Bank-Model.jl")
```

## Development

Run the tests from the repository's root folder:

```julia
julia> ]
pkg> activate .
pkg> test
```

The tests include plotting, so the first run installs Plots. CI runs them on
Julia 1.10 and the latest release for every pull request.

## License

SimEngine is released under the MIT License. See [LICENSE.md](LICENSE.md).
