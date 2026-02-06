module Slicey

using GeometryBasics

# will this fully evaluate the file? will the init_mssg show?
include("Initialize_Message.jl")
include("Import_Geometry.jl")
include("Slicing_Prep.jl")
include("Slicing.jl")

# Need to include a settings file, something with all the 
# print settings, so I don't have to have the user input them
# manually when the run the slicer. 

# geo = imprt_geo("files/cube.stl")



greet() = print("Hello World!")


end # module Slicey
