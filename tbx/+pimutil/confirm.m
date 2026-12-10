function ok = confirm(prompt)
% Ask the user a Y/N question (default yes). Returns true for yes.
    if nargin < 1
        prompt = 'Confirm (Y/N)? ';
    end
    reply = input(prompt, 's');
    ok = isempty(reply) || strcmpi(reply(1), 'Y');
end
