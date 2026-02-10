using GeometryBasics
using Slicey
using StaticArrays

geometry = read_geometry("test/stl_files/cube.stl")

x_min = 200.0 * (1920 / 1080)
build_stage = BuildStage((0.0, x_min), (0.0, 200.0))
projector = Slicey.DLPProjector(build_stage, (1920, 1080))
printer = Slicey.DLPPrinter(build_stage, projector)
slicer = Slicey.DLPSlicer(geometry, printer)
Slicey.center_geometry!(slicer)
Slicey.slice(slicer, 0.1)