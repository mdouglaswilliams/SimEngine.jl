using SimEngine
using Test

# Events used by the tests below. These must be defined at top level.
const LOG = String[]

@event arrive(customer, n::Int) begin
    push!(LOG, "arrive $customer $n")
    customer
end

@event tick() begin
    push!(LOG, "tick")
end

@event delayed(x = 1) begin
    x
end

@event batch(first, rest...) begin
    (first, rest)
end

@event priority(x::Int; level = 0, label::String = "none") begin
    (x, level, label)
end

@event opts(x; kws...) begin
    (x, values(kws))
end

# Processes used by the tests below. Creating them doesn't run their bodies.
using SimEngine: @process, Process, @simulation, Simulation

@process customer(name, n::Int) begin
    println("$name x $n")
end
@process idle() begin nothing end
@process withdefault(x::Int = 1) begin x end
@process group(first, rest...) begin rest end
@process prio(x; level = 0, label::String = "none") begin x end
@process popts(x; kws...) begin x end

@testset "SimEngine.jl" begin
    @test SimEngine.version() isa VersionNumber

    @testset "Event" begin
        e = Event("manual", () -> 42)
        @test e isa SimEngine.ActiveElement
        @test e.name == "manual"
        @test e.proc() == 42
        @test sprint(show, e) == "Event manual"
    end

    @testset "Notice ordering" begin
        Notice = SimEngine.Notice
        a = Notice(1.0, tick())
        b = Notice(2.5, tick())
        c = Notice(2.5, nothing)
        @test a < b
        @test !(b < a)
        @test isless(a, b)
        @test sort([b, a]) == [a, b]
        @test minimum([b, c, a]) === a
        @test SimEngine.islessorequal(a, b)
        @test !SimEngine.islessorequal(b, a)
        @test SimEngine.islessorequal(b, b)
    end

    @testset "Notice ties are first in, first out" begin
        Notice = SimEngine.Notice
        b = Notice(2.5, tick())
        c = Notice(2.5, nothing)
        @test c.seq > b.seq                 # insertion numbers increase
        @test b < c && !(c < b)             # equal times: earlier one first
        @test SimEngine.islessorequal(b, c)
        @test !SimEngine.islessorequal(c, b)

        # Many notices at the same time come out in insertion order,
        # whatever order they are sorted from.
        same = [Notice(5.0, nothing) for _ in 1:20]
        @test sort(reverse(same)) == same
        @test minimum(reverse(same)) === first(same)

        # Time still comes first: a later insertion at an earlier time wins.
        late = Notice(1.0, nothing)
        @test late < first(same)

        # An explicit insertion number is used as given.
        x = Notice(3.0, nothing, 7)
        y = Notice(3.0, nothing, 3)
        @test x.seq == 7
        @test y < x
        @test sort([x, y]) == [y, x]
    end

    @testset "@event creates events without running them" begin
        empty!(LOG)
        e = arrive("Bob", 3)
        @test e isa Event
        @test e.name == "arrive(Bob, 3)"
        @test isempty(LOG)                  # body not run when created
        @test e.proc() == "Bob"
        @test LOG == ["arrive Bob 3"]
        @test sprint(show, e) == "Event arrive(Bob, 3)"
    end

    @testset "@event argument forms" begin
        @test tick().name == "tick()"
        @test delayed().name == "delayed(1)"
        @test delayed(7).name == "delayed(7)"
        @test delayed(7).proc() == 7
        @test batch(1, 2, 3).name == "batch(1, 2, 3)"
        @test batch(1, 2, 3).proc() == (1, (2, 3))
        @test batch(1).name == "batch(1)"
        @test_throws MethodError arrive("Bob", "three")   # n::Int enforced
    end

    @testset "@event keyword arguments" begin
        @test priority(1).name == "priority(1; level=0, label=none)"
        e = priority(1; level = 5, label = "hi")
        @test e.name == "priority(1; level=5, label=hi)"
        @test e.proc() == (1, 5, "hi")
        @test opts(1).name == "opts(1)"
        @test opts(1; a = 2, b = 3).name == "opts(1; a=2, b=3)"
        @test opts(1; a = 2).proc() == (1, (a = 2,))
    end

    @testset "@event rejects bad input" begin
        @test_throws ArgumentError @macroexpand @event notacall begin 1 end
        @test_throws ArgumentError @macroexpand @event f(x) x + 1
        @test_throws ArgumentError @macroexpand @event f(::Int) begin 1 end
    end

    @testset "@process creates processes without running them" begin
        p = customer("Bob", 3)
        @test p isa Process
        @test p isa SimEngine.ActiveElement
        @test p.name == "customer(Bob, 3)"
        @test p.state === :created
        @test !istaskstarted(p.task)        # body not run when created
        @test p.notice.element === p
        @test sprint(show, p) == "Process customer(Bob, 3) [created]"
        @test_throws MethodError customer("Bob", "three")
    end

    @testset "@process argument forms" begin
        @test idle().name == "idle()"
        @test withdefault().name == "withdefault(1)"
        @test withdefault(7).name == "withdefault(7)"
        @test group(1, 2, 3).name == "group(1, 2, 3)"
        @test group(1).name == "group(1)"
        @test prio(1).name == "prio(1; level=0, label=none)"
        @test prio(1; level = 5, label = "hi").name ==
              "prio(1; level=5, label=hi)"
        @test popts(1).name == "popts(1)"
        @test popts(1; a = 2, b = 3).name == "popts(1; a=2, b=3)"
    end

    @testset "@process rejects bad input" begin
        @test_throws ArgumentError @macroexpand @process notacall begin 1 end
        @test_throws ArgumentError @macroexpand @process f(x) x + 1
        @test_throws ArgumentError @macroexpand @process f(::Int) begin 1 end
    end

    @testset "@simulation runs the body in a new simulation" begin
        @test SimEngine.current_simulation === nothing
        sim, task, t = @simulation begin
            (SimEngine.current_simulation, current_task(),
             SimEngine.current_time())
        end
        @test sim isa Simulation
        @test sim.control_task === task     # control task is the body's task
        @test t == 0.0
        @test SimEngine.current_simulation === nothing  # restored afterwards
    end

    @testset "@simulation sim uses the given simulation" begin
        mysim = Simulation()
        sim, task = @simulation mysim begin
            (SimEngine.current_simulation, current_task())
        end
        @test sim === mysim
        @test mysim.control_task === task   # set when the run starts
        @test task !== current_task()
        @test SimEngine.current_simulation === nothing
        # The simulation expression is evaluated in the caller's scope
        @test (@simulation Simulation() begin 42 end) == 42
    end

    @testset "simulations nest" begin
        outer = Simulation()
        inner = Simulation()
        seen = @simulation outer begin
            during = @simulation inner begin
                SimEngine.current_simulation
            end
            (during, SimEngine.current_simulation)
        end
        @test seen[1] === inner
        @test seen[2] === outer             # outer restored after inner
        @test SimEngine.current_simulation === nothing
    end

    @testset "@simulation rethrows errors and still restores" begin
        err = try
            @simulation begin
                error("boom")
            end
            nothing
        catch e
            e
        end
        @test err isa TaskFailedException
        @test err.task.exception == ErrorException("boom")
        @test SimEngine.current_simulation === nothing
    end

    @testset "process tracing uses @printf" begin
        out = mktemp() do path, io
            redirect_stdout(io) do
                @simulation begin
                    p = idle()
                    SimEngine.process_state!(p, :active)   # trace off
                    SimEngine.current_trace!(true)
                    SimEngine.process_state!(p, :working)  # trace on
                end
            end
            close(io)
            read(path, String)
        end
        @test out == "    0.000: Process idle() [working]\n"
    end
end
