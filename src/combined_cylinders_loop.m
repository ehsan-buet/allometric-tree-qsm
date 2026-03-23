function unified_cylinders = combined_cylinders_loop(unified_cylinders, cylinders, index1, index2, position)
    
    % Calculate total volume and total length
    total_volume = 0;
    start_point = cylinders.start(index1, :, :);
    end_point = cylinders.start(index2, :, :);

    for i = index1:index2
        cylinder_volume = pi * (cylinders.radius(i)^2) * cylinders.length(i);
        total_volume = total_volume + cylinder_volume;
        
    end
    
    if index1==index2
        combined_length = cylinders.length(index1);
        combined_radius = cylinders.radius(index1);
        combined_axis = cylinders.axis(index1, :, :);
        normAxisDirection = norm(combined_axis);
        end_point = start_point + cylinders.length(index1) * normAxisDirection;
    else
        end_point = cylinders.start(index2, :, :) + cylinders.length(index2) * cylinders.axis(index2, :, :);
        combined_length = norm(end_point - start_point);

        % Calculate the radius of the new cylinder that maintains the total volume
        combined_radius = sqrt(total_volume / (pi * combined_length));

        % Calculate combined axis
        % combined_axis = (cylinders.axis(index1, :, :) + cylinders.axis(index2, :, :)) / 2; % old logic
        difference_vector = end_point - start_point;
        norm_diff = norm(difference_vector);
        combined_axis = difference_vector / norm_diff;

        % normAxisDirection = combined_axis / norm(combined_axis);

        % Update end_point based on the total length and direction
        % end_point = start_point + combined_length * normAxisDirection;
    end
    % Define the combined cylinder
    unified_cylinders.radius(position) = combined_radius;
    unified_cylinders.length(position) = combined_length;
    unified_cylinders.start(position, :) = start_point;
    unified_cylinders.end(position, :) = end_point;
    unified_cylinders.axis(position, :) = combined_axis;

    % branch order selection

    if cylinders.BranchOrder(index1) ~= cylinders.BranchOrder(index2) 
        unified_cylinders.BranchOrder(position) = cylinders.BranchOrder(index1);
    else
        unified_cylinders.BranchOrder(position) = cylinders.BranchOrder(index1);
    end

end