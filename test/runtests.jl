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

@testset "SimEngine.jl" begin
    @test SimEngine.version() isa VersionNumber

    @testset "Event" begin
        e = Event("manual", () -> 42)
        @test e isa SimEngine.ActiveElement
        @test e.name == "manual"
        @test e.proc() == 42
        @test sprint(show, e) == "Event manual"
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
end
