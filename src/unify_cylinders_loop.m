function unified_cylinders = unify_cylinders_loop(cylinders, angle_threshold)
    % Initialize variables
    start_index = 1; 
    position = 1; % unified cylinder array position
    current_index = start_index;

    % Initialize an empty struct for unified cylinders
    unified_cylinders = struct('radius', [], 'length', [], 'start', [zeros(1,3)], 'end', [zeros(1,3)], ...
        'axis', [zeros(1,3)], 'parent', [], 'extension', [], 'added', [], 'UnmodRadius', [], 'branch', [], ...
        'BranchOrder', [], 'PositionInBranch', []);
    

    while start_index <= length(cylinders.radius)
        last_index = current_index;

        % Iterate through cylinders
        while current_index > 0 && current_index <= length(cylinders.radius)
            % Find the extension cylinder
            extension_index = cylinders.extension(current_index);

            % Check if the extension index is zero (end of branch)
            if extension_index == 0
                last_index = current_index;
                break; % End of branch
            end

            % Calculate angle difference
            axis_current = cylinders.axis(current_index,:,:);
            axis_extension = cylinders.axis(extension_index, :, :);
            angle_diff = acosd(dot(axis_current, axis_extension));  % Vectors are normalized

            % Check if angle difference exceeds threshold
            if angle_diff > angle_threshold
                last_index = current_index;
                break; % Stop combining at this point
            end

            % Move to the next cylinder
            current_index = extension_index;
        end

        % Combine the cylinders and add to the unified_cylinders array
        [unified_cylinders] = combined_cylinders_loop(unified_cylinders, cylinders, start_index, last_index, position);
        position = position + 1; 

        % Update start_index for the next iteration
        start_index = last_index + 1;
        current_index = start_index;
    end
end
