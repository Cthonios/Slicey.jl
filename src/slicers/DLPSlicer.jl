# TODO we should really break out the projector
# stuff from the rest of the build stage...
struct DLPBuildStage{I <: Integer, T} <: AbstractBuildStage{T}
    bb::GeometryBasics.HyperRectangle{3, T}
    pixel_count::NTuple{2, I}
    resolution::NTuple{2, T}
end

function DLPBuildStage(
    x_bounds::NTuple{2, T}, 
    y_bounds::NTuple{2, T},
    pixel_count::NTuple{2, I}
) where {I <: Integer, T <: Number}
    xmin, xmax = x_bounds
    ymin, ymax = y_bounds
    xlen, ylen = Float32(xmax - xmin), Float32(ymax - ymin)
    xres = xlen / pixel_count[1]
    yres = ylen / pixel_count[2]

    bb = GeometryBasics.HyperRectangle{3, Float32}((xmin, ymin, 0), (xlen, ylen, 0))
    return DLPBuildStage(bb, pixel_count, (xres, yres))
end

# this z height might not be right
function pixel_centroid(build_stage::DLPBuildStage, i::Int, j::Int, z::T) where T <: Number
    # x = build_stage.bb.origin[1] + (j + 0.5f0) * build_stage.resolution[1]
    # y = build_stage.bb.origin[2] + (i + 0.5f0) * build_stage.resolution[2]
    x = build_stage.bb.origin[1] + (j - 0.5f0) * build_stage.resolution[1]
    y = build_stage.bb.origin[2] + (i - 0.5f0) * build_stage.resolution[2]
    return Vec3{T}(x, y, z)
end

struct DLPPrinter{B <: DLPBuildStage} <: AbstractPrinter{B}
    build_stage::B
end

struct DLPSlicer{G <: AbstractPartGeometry, P <: DLPPrinter} <: AbstractSlicer{G, P}
    geometry::G
    printer::P
end

function DLPSlicer(build_stage::DLPBuildStage, geometry_file::String)
    geometry = STLGeometry(geometry_file)
    printer = DLPPrinter(build_stage)
    return DLPSlicer(geometry, printer)
end

function slice(
    slicer::DLPSlicer, z_height;
    sample_method = :brute_force,
    parallelism = :serial
)
    z_heights = layer_heights(slicer, z_height)
    slice(
        slicer, z_heights, Val{parallelism}();
        sample_method = sample_method
    )
end

function slice(
    slicer::DLPSlicer, z_heights, ::Val{:serial};
    sample_method = :brute_force
)
    img_file_base = splitext(slicer.geometry.file_name)[1]
    image = zeros(Bool, slicer.printer.build_stage.pixel_count[2], slicer.printer.build_stage.pixel_count[1])
    sample_method = Val{sample_method}()
    for (n, z) in enumerate(z_heights)
        @info "Slicing layer $n"
        fill!(image, 0)
        _process_layer!(image, slicer, z, sample_method)
        img_file = img_file_base * "_$(lpad(n, 6, "0")).bmp"
        img = Gray.(image)
        save(img_file, img)
    end
end

# some internals
function _process_layer!(image, slicer::DLPSlicer, z::T, ::Val{:brute_force}) where T <: Number
    # create image thing to sample over
    for i in 1:slicer.printer.build_stage.pixel_count[2]
        for j in 1:slicer.printer.build_stage.pixel_count[1]
            cent = pixel_centroid(slicer.printer.build_stage, i, j, z)
            cent = SVector{3, T}(cent...)
            # now loop over STL triangles
            hits = 0
            for tri in axes(slicer.geometry.face_points, 2)
                v0 = SVector{3, T}(slicer.geometry.face_points[1, tri]...)
                v1 = SVector{3, T}(slicer.geometry.face_points[2, tri]...)
                v2 = SVector{3, T}(slicer.geometry.face_points[3, tri]...)
                ray_intersects_triangle(cent, RAY_DIR, v0, v1, v2) && (hits += 1)
            end

            image[i, j] = isodd(hits)
        end
    end
end
