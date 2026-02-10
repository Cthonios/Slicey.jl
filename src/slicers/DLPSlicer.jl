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

function build_pixel_centroids(printer::DLPPrinter, z)
    projector = printer.projector
    centroids = zeros(Float32, 3, projector.pixel_count[2] * projector.pixel_count[1])
    n = 1
    for j in 1:projector.pixel_count[1]
        for i in projector.pixel_count[2]
            centroids[:, n] .= pixel_centroid(printer, i, j, z)
            n = n + 1
        end
    end
    return centroids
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
    timer::TimerOutput
end

function slice(
    slicer::DLPSlicer, z_height;
    sample_method = :brute_force,
    parallelism = :serial
)
    @timeit slicer.timer "Z height calculate" begin
        z_heights = layer_heights(slicer, z_height)
    end
    @timeit slicer.timer "Slice" begin
        slice(
            slicer, z_heights, Val{parallelism}();
            sample_method = sample_method
        )
    end
end

function slice(
    slicer::DLPSlicer, z_heights, ::Val{:serial};
    k_nearest_neighbors = 12,
    sample_method = :brute_force
)
    img_file_base = splitext(slicer.geometry.file_name)[1]
    projector = slicer.printer.projector
    image = zeros(Bool, projector.pixel_count[2], projector.pixel_count[1])
    img = Gray.(image)
    sample_method = Val{sample_method}()

    if sample_method == Val{:kdtree}()
        @timeit slicer.timer "Build kdtree" begin
            # idxs = Int32[]
            # dists = Float32[]

            # creating one for each thread so we don't overwrite
            idxs = [zeros(Int32, k_nearest_neighbors) for n in 1:Threads.nthreads()]
            dists = [zeros(Float32, k_nearest_neighbors) for n in 1:Threads.nthreads()]
            tree = build_face_centroid_kdtree(slicer.geometry)
        end
    elseif sample_method == Val{:bvh}()
        bvh = build_triangle_bvh(slicer.geometry)
    end
    Threads.@threads for (n, z) in collect(enumerate(z_heights))
        @timeit slicer.timer "Layer slice" begin
            @info "Slicing layer $n"
            fill!(image, 0)
            @timeit slicer.timer "Process layer" begin
                if sample_method == Val{:kdtree}()
                    tid = Threads.threadid()
                    _process_layer!(image, slicer, z, sample_method, tree, idxs[tid], dists[tid])
                elseif sample_method == Val{:bvh}()
                    _process_layer!(image, slicer, z, sample_method, bvh)
                else
                    _process_layer!(image, slicer, z, sample_method)
                end
            end
            @timeit slicer.timer "Create image" begin
                map!(Gray, img, image)
            end
            @timeit slicer.timer "Save image" begin
                img_file = img_file_base * "_$(lpad(n, 6, "0")).bmp"
                save(img_file, img)
            end
        end
    end
end

# some internals
function _process_layer!(image, slicer::DLPSlicer, z::T, ::Val{:brute_force}) where T <: Number
    projector = slicer.printer.projector
    # create image thing to sample over
    for i in 1:projector.pixel_count[2]
        for j in 1:projector.pixel_count[1]
            # @timeit slicer.timer "Pixel geometry search" begin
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
            # end
        end
    end
end

function _process_layer!(image, slicer::DLPSlicer, z::T, ::Val{:bvh}, bvh) where T <: Number
    projector = slicer.printer.projector
    # create image thing to sample over
    for i in 1:projector.pixel_count[2]
        for j in 1:projector.pixel_count[1]
            cent = pixel_centroid(slicer.printer, i, j, z)
            cent = SVector{3, T}(cent...)
            # empty!(idxs)
            # empty!(dists)
            image[i, j] = point_in_mesh(slicer.geometry, bvh, cent)
        end
    end
end

function _process_layer!(image, slicer::DLPSlicer, z::T, ::Val{:kdtree}, tree, idxs, dists) where T <: Number
    projector = slicer.printer.projector
    # create image thing to sample over
    for i in 1:projector.pixel_count[2]
        # @show i
        for j in 1:projector.pixel_count[1]
            # @timeit slicer.timer "Pixel geometry search" begin
                cent = pixel_centroid(slicer.printer, i, j, z)
                cent = SVector{3, T}(cent...)
                # empty!(idxs)
                # empty!(dists)
                image[i, j] = point_in_mesh(slicer.geometry, tree, idxs, dists, cent)
            # end
        end
    end
end
