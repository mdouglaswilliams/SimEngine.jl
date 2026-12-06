using SimEngine
using Test

@testset "SimEngine.jl" begin
    @test SimEngine.version() isa VersionNumber
end
