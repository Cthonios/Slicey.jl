using GeometryBasics

# Functions for preping the geometry/calculating parameters
# for slicing.


# calulate the number of layers and their heights
function num_layers_heights(geometry, z_height, Auto_adjust=false, Adjust_Layers=2)
    # find the bounding box of the model
    bbox = Rect3d(geometry)

    # calculate the number of layers in the that will be needed
    # this is a float. 
    n_lay = bbox.widths[3] / z_height

    # round down on the number of layers. This should make
    # parts always exact or smaller than the design.
    n_lay_int = floor(Int, n_lay)
    
    # if you want to guarantee the exact size, we will need
    # variable layer height. So this calculates the difference
    # and shrinks n layers at the "top" to fit the exact size
    if Auto_adjust == true
        # calculate if the layer height and geometry divide evenly
        remainder = n_lay - fld(bbox.widths[3], z_height)

        # if the layers don't divide properly, then
        if remainder > 0.0
            # add an extra layer to the rounded down
            # layer count
            n_lay_int = n_lay_int + 1

            # create an array of zeros for the layer height
            lyr_hght = zeros(n_lay_int)
            
            # for each layer, make it the standard layer height
            for i in eachindex(lyr_hght)
                lyr_hght[i] = z_height
            end

            # for the last Adjust_Layers, shrink to fit the 
            # dimensions of the model
            if n_lay_int >= Adjust_Layers

                # calculate the gap between the last unadjusted 
                # layer at z_height and the dimensions of the 
                # geometry
                gap = z_height*((Adjust_Layers-1) + remainder)

                # calculate the new layer heights
                new_lyr_hght = gap / Adjust_Layers
                
                # iterate through the adjusted layers and replace
                # the respective layer heights with the new ones.                
                for i in (n_lay_int-Adjust_Layers+1):n_lay_int
                    lyr_hght[i] = new_lyr_hght
                end
            
            # if you are trying to adjust too many layers, throw error
            else
                throw(DomainError(Adjust_Layers,"Trying to adjust too many layers"))
            end 
        end
        
        
    else
        lyr_hght = zeros(n_lay_int)
        for i in eachindex(lyr_hght)
            lyr_hght[i] = z_height
        end
    end
    return n_lay_int, lyr_hght
end


