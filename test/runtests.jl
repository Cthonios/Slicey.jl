using Aqua
using JSON
using Slicey
using Test

include("TestPrinterSettings.jl")

@testset "Aqua Testing" begin
    Aqua.test_all(Slicey)
end
