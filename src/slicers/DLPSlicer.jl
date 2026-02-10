struct DLPProjector{I <: Integer, T <: Number}
    pixel_count::NTuple{2, I}
    resolution::NTuple{2, T}
end

function DLPProjector(
    build_stage::BuildStage{T},
    pixel_count::NTuple{2, I}
) where {T <: Number, I <: Integer}
    xres = build_stage.bb.widths[1] / pixel_count[1]
    yres = build_stage.bb.widths[2] / pixel_count[2]
    return DLPProjector(pixel_count, (xres, yres))
end

struct DLPPrinter{I <: Integer, T <: Number} <: AbstractPrinter{T}
    build_stage::BuildStage{T}
    projector::DLPProjector{I, T}
end

# this z height might not be right
function pixel_centroid(printer::DLPPrinter, i::Int, j::Int, z::T) where T <: Number
    # x = build_stage.bb.origin[1] + (j + 0.5f0) * build_stage.resolution[1]
    # y = build_stage.bb.origin[2] + (i + 0.5f0) * build_stage.resolution[2]
    bs, pro = printer.build_stage, printer.projector
    x = bs.bb.origin[1] + (j - 0.5f0) * pro.resolution[1]
    y = bs.bb.origin[2] + (i - 0.5f0) * pro.resolution[2]
    return Vec3{T}(x, y, z)
end

struct DLPSlicer{G <: AbstractPartGeometry, P <: DLPPrinter} <: AbstractSlicer{G, P}
    geometry::G
    printer::P
end

# function DLPSlicer(build_stage::BuildStage, geometry_file::String)
#     geometry = STLGeometry(geometry_file)
#     printer = DLPPrinter(build_stage)
#     return DLPSlicer(geometry, printer)
# end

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
    projector = slicer.printer.projector
    image = zeros(Bool, projector.pixel_count[2], projector.pixel_count[1])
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
    projector = slicer.printer.projector
    # create image thing to sample over
    for i in 1:projector.pixel_count[2]
        for j in 1:projector.pixel_count[1]
            cent = pixel_centroid(slicer.printer, i, j, z)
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
