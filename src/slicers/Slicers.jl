# abstract type AbstractBuildStage{T <: Number} end

struct BuildStage{T <: Number}
    bb::GeometryBasics.HyperRectangle{3, T}
end

function BuildStage(
    x_bounds::NTuple{2, T}, 
    y_bounds::NTuple{2, T}
) where T <: Number
    xmin, xmax = x_bounds
    ymin, ymax = y_bounds
    xlen, ylen = Float32(xmax - xmin), Float32(ymax - ymin)
    bb = GeometryBasics.HyperRectangle{3, Float32}((xmin, ymin, 0), (xlen, ylen, 0))
    return BuildStage{Float32}(bb)
end

function bounding_box(build_stage::BuildStage)
    return build_stage.bb
end

function centroid(build_stage::BuildStage)
    bb = bounding_box(build_stage)
    return (bb.origin + (bb.origin + bb.widths)) / 2
end

abstract type AbstractPrinter{
    # B <: AbstractBuildStage
    T <: Number
} end

# TODO also we can add some
# translate, rotate, scale methods
# and have these check if the geometry/build stage
# combination break things

abstract type AbstractSlicer{
    # B <: AbstractBuildStage,
    G <: AbstractPartGeometry,
    P <: AbstractPrinter
} end

function center_geometry!(slicer::AbstractSlicer)
    bs_center = centroid(slicer.printer.build_stage)
    geo_center = centroid(slicer.geometry)
    geo_center = typeof(geo_center)(geo_center[1], geo_center[2], 0)
    # making z element zero since we're only centering in x-y
    # TODO check that the geo_bb widths fit within bs_bb widths
    trans = bs_center - geo_center
    translate!(slicer.geometry, trans)
    return nothing
end

function layer_heights(
    slicer::AbstractSlicer,
    z_height,
    adjust_layers = 2,
    auto_adjust = false
)
    # if you want to guarantee the exact size, we will need
    # variable layer height. So this calculates the difference
    # and shrinks n layers at the "top" to fit the exact size
    bbox = bounding_box(slicer.geometry)
    n_lay = num_layers(slicer, z_height)

    if auto_adjust
        # calculate if the layer height and geometry divide evenly
        remainder = n_lay - fld(bbox.widths[3], z_height)

        # if the layers don't divide properly, then
        if remainder > 0.0
            # add an extra layer to the rounded down
            # layer count
            n_lay_int = n_lay_int + 1

            # create an array of zeros for the layer height
            lyr_hght = zeros(Float32, n_lay_int)
            
            # for each layer, make it the standard layer height
            for i in eachindex(lyr_hght)
                lyr_hght[i] = z_height
            end

            # for the last Adjust_Layers, shrink to fit the 
            # dimensions of the model
            if n_lay >= adjust_layers

                # calculate the gap between the last unadjusted 
                # layer at z_height and the dimensions of the 
                # geometry
                gap = z_height * ((adjust_layers - 1) + remainder)

                # calculate the new layer heights
                new_lyr_hght = gap / adjust_layers
                
                # iterate through the adjusted layers and replace
                # the respective layer heights with the new ones.                
                for i in (n_lay_int - adjust_layers + 1):n_lay
                    lyr_hght[i] = new_lyr_hght
                end
            
            # if you are trying to adjust too many layers, throw error
            else
                throw(DomainError(adjust_layers, "Trying to adjust too many layers"))
            end 
        end
    else
        lyr_hght = zeros(Float32, n_lay)
        for i in eachindex(lyr_hght)
            lyr_hght[i] = z_height
        end
    end
    return lyr_hght
end

function num_layers(slicer::AbstractSlicer, z_height)
    # find the bounding box of the model
    # bbox = Rect3d(geometry)
    bbox = bounding_box(slicer.geometry)

    # calculate the number of layers in the that will be needed
    # this is a float. 
    n_lay = bbox.widths[3] / z_height

    # round down on the number of layers. This should make
    # parts always exact or smaller than the design.
    n_lay_int = floor(Int, n_lay)
    return n_lay_int
end

# actual slicer implementations
include("DLPSlicer.jl")
include("ExtrusionSlicer.jl")
