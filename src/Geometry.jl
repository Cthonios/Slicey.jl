# randomish vector for ray tracing
const RAY_DIR = SVector{3, Float32}(1.0, 0.37, 0.19) / norm(SVector{3, Float32}(1.0, 0.37, 0.19))
# const RAY_DIR = SVector{3, Float32}(0, 0, 1)


abstract type AbstractPartGeometry end
function bounding_box end
function scale! end
function translate! end

# we want to make the storage array types
# "AbstractArray" arrays as this will allow us
# to use the same exact type for when we
# move the arrays to GPU arrays
struct STLGeometry{
    I             <: Integer, # integer type for indexing
    F             <: Number,  # floating point type, should really always be Float32
    Faces         <: AbstractVector{NgonFace{3, OffsetInteger{-1, I}}}, # face type
    FaceCentroids <: AbstractVector{Point{3, F}},
    FacePoints    <: AbstractMatrix{Point{3, F}},
    Vertices      <: AbstractVector{Point{3, F}}
} <: AbstractPartGeometry
    file_name::String
    face_centroids::FaceCentroids
    face_points::FacePoints
    faces::Faces
    vertices::Vertices
end

function STLGeometry(geometry_file::String)
    # should probably add some checks
    # that this is actually an STL file
    # since MeshIO load also works for obj/ply etc.
    # This type will likely have methods hardcoded
    # to STL. Any shared behavior between other
    # other file types we'll dispatch on AbstractPartGeometry
    mesh_in = load(geometry_file)
    vs = mesh_in.position
    fs = mesh_in.faces
    face_pts = Matrix{Point{3, Float32}}(undef, 3, length(fs))
    for (n, face) in enumerate(fs)
        face_pts[1, n] = vs[face[1]]
        face_pts[2, n] = vs[face[2]]
        face_pts[3, n] = vs[face[3]]
    end
    face_ctds = face_ctds = [(t[1] + t[2] + t[3]) / 3 for t in eachcol(face_pts)]
    return STLGeometry(geometry_file, face_ctds, face_pts, fs, vs)
end

# this is shim code to move STLGeometry to the GPU (or other "devices")
function Adapt.adapt_structure(to, geometry::STLGeometry)
    return STLGeometry(
        geometry.file_name, # note strings don't work on GPU, so this isn't moved
        adapt(to, geometry.face_centroids),
        adapt(to, geometry.face_points),
        adapt(to, geometry.faces),
        adapt(to, geometry.vertices)
    )
end

function Base.show(io::IO, geometry::STLGeometry)
    println(io, typeof(geometry).name.name, ":")
    println(io, "  File name           = $(geometry.file_name)")
    println(io, "  Face storage type   = $(eltype(geometry.faces))")
    println(io, "  Vertex storage type = $(eltype(geometry.vertices))")
    println(io, "  Number of faces     = $(length(geometry.faces))")
    println(io, "  Number of vertices  = $(length(geometry.vertices))")
end

function bounding_box(geometry::STLGeometry)
    return Rect3(geometry.vertices)
end

function build_face_centroid_kdtree(geometry::STLGeometry)
    kdtree = KDTree(reduce(hcat, face_centroids(geometry)))
    return kdtree
end

function build_triangle_bvh(
    geometry::STLGeometry;
    volume_type = ImplicitBVH.BBox{Float32}
)
    vs = geometry.vertices
    bs = Vector{ImplicitBVH.BoundingVolume{volume_type, Int32, UInt32}}(undef, length(geometry.faces))
    for (i, face) in enumerate(geometry.faces)
        # @show face
        bs[i] = ImplicitBVH.BoundingVolume(volume_type(vs[face[1]], vs[face[2]], vs[face[3]]), Int32(i), UInt32(0))
        # @show sphere
    end
    return BVH(bs, ImplicitBVH.BBox{Float32})
end

function centroid(geometry::STLGeometry)
    bb = bounding_box(geometry)
    return (bb.origin + (bb.origin + bb.widths)) / 2
end

function face_centroids(geometry::STLGeometry)
    return geometry.face_centroids
end

function face_points(geometry::STLGeometry)
    return geometry.face_points
end

function point_in_mesh(
    geometry::STLGeometry,
    bvh::BVH,
    p::SVector{3, T}
) where T <: Number
    face_pts = face_points(geometry)
    # Fixed ray direction
    dir    = Vec3{Float32}(1f0, 0f0, 0f0)
    invdir = Vec3{Float32}(1f0 / dir[1], Inf32, Inf32)
    hits = 0
    traverse(bvh) do node
        if node.isleaf
            for i in node.indices
                # tri = triangles[idx]
                v0 = SVector{3, T}(face_pts[1, i]...)
                v1 = SVector{3, T}(face_pts[2, i]...)
                v2 = SVector{3, T}(face_pts[3, i]...)

                if ray_triangle_intersect(p, dir, v0, v1, v2)
                    hits += 1
                end
            end
        else
            ray_bbox_intersect(p, invdir, node.bbox)
        end
    end

    return isodd(hits)
end

function point_in_mesh(
    geometry::STLGeometry,
    tree, idxs, dists,
    p::SVector{3, T};
    # k_nearest_neighbors = 3,
    radius = T(Inf)
) where T <: Number
    # all allocations are coming from this guy below
    # idxs = inrange(tree, p, radius)
    # inrange!(idxs, tree, p, radius)
    knn!(idxs, dists, tree, p, length(idxs))
    # @show size(idxs)
    face_pts = face_points(geometry)
    hits = 0
    for i in idxs
        v0 = SVector{3, T}(face_pts[1, i]...)
        v1 = SVector{3, T}(face_pts[2, i]...)
        v2 = SVector{3, T}(face_pts[3, i]...)
        ray_intersects_triangle(p, RAY_DIR, v0, v1, v2) && (hits += 1)
    end

    isodd(hits)
end

@inline function ray_bbox_intersect(
    origin::Vec3{Float32},
    invdir::Vec3{Float32},
    bbox::ImplicitBVH.BBox{Float32},
)::Bool
    t1 = (bbox.min .- origin) .* invdir
    t2 = (bbox.max .- origin) .* invdir

    tmin = maximum(min.(t1, t2))
    tmax = minimum(max.(t1, t2))

    return tmax ≥ max(tmin, 0f0)
end

@inline function ray_intersects_triangle(
    orig::SVector{3, T},
    dir::SVector{3, T},
    v0::SVector{3, T},
    v1::SVector{3, T},
    v2::SVector{3, T},
) where T <: Number
    # eps = T(1e-12)
    eps_T = eps(1e-7)

    # Jitter ray origin
    orig = orig + SVector(eps_T, eps_T, 0)

    e1 = v1 - v0
    e2 = v2 - v0
    h  = cross(dir, e2)
    a  = dot(e1, h)

    abs(a) < eps_T && return false

    f = 1.0 / a
    s = orig - v0
    u = f * dot(s, h)
    (u < 0 || u > 1) && return false

    q = cross(s, e1)
    v = f * dot(dir, q)
    (v < 0 || u + v > 1) && return false

    t = f * dot(e2, q)
    t > eps_T
end
# @inline function ray_intersects_triangle(orig, dir, v0, v1, v2)
#     eps_T = eps(eltype(orig))

#     # Ignore downward-facing triangles
#     n = cross(v1 - v0, v2 - v0)
#     n[3] <= eps_T && return false

#     # Jitter ray origin
#     orig = orig + SVector(eps_T, eps_T, 0)

#     e1 = v1 - v0
#     e2 = v2 - v0
#     h  = cross(dir, e2)
#     a  = dot(e1, h)

#     abs(a) < eps_T && return false

#     f = inv(a)
#     s = orig - v0
#     u = f * dot(s, h)
#     (u <= 0 || u >= 1) && return false

#     q = cross(s, e1)
#     v = f * dot(dir, q)
#     (v <= 0 || u + v >= 1) && return false

#     t = f * dot(e2, q)
#     t > eps_T
# end


# wrapper method to allow you to initialize any type
# of geometry based on file extension type
function read_geometry(geometry_file::String)
    ext = lowercase(splitext(geometry_file)[2])
    if ext == ".stl"
        return STLGeometry(geometry_file)
    else
        throw(ArgumentError("Unsupported file type with extension $ext"))
    end
end

function translate!(
    geometry::STLGeometry{I, T, FP, FC, F, V},
    p::Vec{3, T}
) where {I, T, FP, FC, F, V}
    vs = geometry.vertices
    # move vertices to their correct locations
    for n in axes(geometry.vertices, 1)
        vs[n] += p
    end
    _update_face_points_and_centroids!(geometry)
    return nothing
end

# helper method for when we rotate/scale/translates
# using convention that _ in front of method name means its "private"
# TODO if we make this a KernelAbstractions.jl kernel it will run
# on the CPU and GPU
function _update_face_points_and_centroids!(geometry::STLGeometry)
    vs = geometry.vertices
    fps = geometry.face_points
    # update face points and centroids
    for (n, face) in enumerate(geometry.faces)
        fps[1, n] = vs[face[1]]
        fps[2, n] = vs[face[2]]
        fps[3, n] = vs[face[3]]
        geometry.face_centroids[n] = (fps[1, n] + fps[2, n] + fps[3, n]) / 3
    end
end
