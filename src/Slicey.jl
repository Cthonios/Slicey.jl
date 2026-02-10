module Slicey

# exported names make it so we can do e.g.
# read_geometry(...) instead of
# Slicey.read_geometry(...)
# you have to be careful of conflicting names though
export BuildStage
export read_geometry

using Adapt
using FileIO
using GeometryBasics
using ImageCore
using ImageIO
using ImageMagick
using ImplicitBVH
using JSON
using LinearAlgebra
using MeshIO
using NearestNeighbors
using StaticArrays
using TimerOutputs

# will this fully evaluate the file? will the init_mssg show?
include("Geometry.jl")
include("InitializeMessage.jl")
# re-incroporate TODO
# include("Slicing_Prep.jl")
# include("Slicing.jl")
include("Settings.jl")
include("slicers/Slicers.jl")

# Need to include a settings file, something with all the 
# print settings, so I don't have to have the user input them
# manually when the run the slicer. 

end # module Slicey
