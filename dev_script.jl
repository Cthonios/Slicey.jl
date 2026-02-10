using GeometryBasics
using ImplicitBVH
using Slicey
using StaticArrays
using TimerOutputs

# geometry = read_geometry("test/stl_files/Stanford_Bunny.stl")
geometry = read_geometry("test/stl_files/cube.stl")

x_min = 200.0 * (1920 / 1080)
build_stage = BuildStage((0.0, x_min), (0.0, 200.0))
projector = Slicey.DLPProjector(build_stage, (1920, 1080))
printer = Slicey.DLPPrinter(build_stage, projector)
slicer = Slicey.DLPSlicer(geometry, printer, TimerOutput())
Slicey.center_geometry!(slicer)

bvh = Slicey.build_triangle_bvh(slicer.geometry)
pixel_centroids = Slicey.build_pixel_centroids(slicer.printer, 20.0)
dirs = zeros(eltype(pixel_centroids), size(pixel_centroids)...)
# dirs[1, :] .= 1f0
for n in axes(dirs, 2)
    dirs[:, n] .= Slicey.RAY_DIR
end
# dirs

trav = traverse_rays(bvh, pixel_centroids, dirs)

counts = zeros(Int, size(dirs, 2))
vs = slicer.geometry.vertices

for (ray_idx, leaf_idx) in trav.contacts
    @show leaf_idx
    tri = slicer.geometry.faces[leaf_idx]
    p0 = SVector{3, Float32}(@views pixel_centroids[:, ray_idx]...)
    v0 = SVector{3, Float32}(vs[tri[1]]...)
    v1 = SVector{3, Float32}(vs[tri[2]]...)
    v2 = SVector{3, Float32}(vs[tri[3]]...)
    if Slicey.ray_intersects_triangle(p0, Slicey.RAY_DIR, v0, v1, v2)
        counts[ray_idx] += 1
    end
end
# Slicey.slice(slicer, 0.1; sample_method = :bvh)
# slicer.timer