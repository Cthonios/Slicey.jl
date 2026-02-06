using GeometryBasics

function element_z_ranges(geometry)
    # TODO: calculate the z-range for each element
    # to make determining the elements in a layer 
    # faster/easier/not hidden in the one slicing 
    # step.
    z_ranges = zeros(Float32, length(geometry), 2)
    
    # iterate over every element to find the 
    # maximum and minimum z-value for each.

    for i in 1:length(geometry)

        # combine the z-values of all the vertices in the triangle, convert to float 64
        z_values = ([geometry[i][1][3], geometry[i][2][3], geometry[i][3][3]])

        # Calculate the minimum and maximum z values for a triangle, add to element
        # range array z_ranges
        # println(typeof(i))
        z_ranges[i,1] = minimum(z_values)
        z_ranges[i,2] = maximum(z_values)
    end
    return z_ranges
end

function is_in_layer(z_range_array, z)
    
    # find the number of elements in the model
    num_elements = size(z_range_array)[1]

    # initiate an array with the number of elements
    # for storing if the print layer is includes the 
    # respective element.
    element_in_layer = BitArray(undef,(num_elements,1))

    # determine whether element is inlcuded in layer
    for element in 1:num_elements
        # if the layer is between or equal to the z-range of 
        # the element, then assign it to 1
        if z_range_array[element,1] <= z <= z_range_array[element,2]
            element_in_layer[element] = true
        end
    end
    return element_in_layer
end

function perimeter_segments(geometry, elements_in_layer)
    # TODO: Calculate the line segments created by the 
    # intersection of the z-height and the element in 
    # the layer.

end


function perimeter_array(geometry, z)
    # TODO: Generate an array describing 
    # the perimeter(s) of a given layer

    # generate array of the z-ranges of
    # all elements in the model
    z_ranges = element_z_ranges(geometry)

    # boolean of elements that span the layer, z
    valid_elements = is_in_layer(z_ranges,z)

    # wh
    not_in_layer = findall(x->x=false,valid_elements)
    

end