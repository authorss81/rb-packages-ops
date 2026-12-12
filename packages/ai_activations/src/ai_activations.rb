// ai_activations — pure Redblue neural network activation functions.
//
// Every public function accepts either a single finite number or a non-empty
// list of finite numbers (elementwise) unless noted otherwise. Inputs are never
// modified. Invalid input fails through Redblue's normal runtime assertion path
// so callers can recover with try/catch.
//
// Numerical stability:
//   sigmoid and tanh avoid exp overflow by only exponentiating non-positive
//   arguments. tanh uses a small-argument series before the exp form so tiny
//   inputs keep their exact sign and magnitude instead of collapsing to zero.
//   softmax subtracts the maximum score before exponentiating and clamps
//   vanishing contributions, which is the standard stable formulation.
//
// Hardening:
//   Inputs are checked for finiteness (NaN and infinity are rejected even if a
//   future runtime starts producing them from arithmetic), lists are capped at
//   AA_MAX_VECTOR_LENGTH entries so a single call stays inside the VM step
//   budget, and result lists are built with in-place append rather than
//   copy-on-push so large inputs stay linear. leaky_relu rejects finite inputs
//   whose scaled result would leave the finite double range instead of letting
//   the multiplication abort with a native overflow error.
//
// Ported conventions:
//   PyTorch activation semantics     BSD-3-Clause  https://pytorch.org
//   SciPy special.softmax            BSD-3-Clause  https://scipy.org
//   NumPy argmax tie handling        BSD-3-Clause  https://numpy.org
module ai_activations
    constant AA_MAX_VECTOR_LENGTH to 131072
    constant AA_SOFTMAX_FLOOR to 745
    constant AA_TANH_SERIES_LIMIT to 0.0001
    constant AA_MAX_FINITE to 179769313486231570000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
    to _aa_fail(reason)
        assert(no, "ai_activations: " + reason)
    end
    to _aa_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end
    to _aa_is_number_vector(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        if length(value) > AA_MAX_VECTOR_LENGTH then
            give back no
        end
        for each aa_inv_item in value
            if not _aa_is_finite_number(aa_inv_item) then
                give back no
            end
        end
        give back yes
    end
    to _aa_checked_vector(value, label)
        if is_list(value) then
            if length(value) > AA_MAX_VECTOR_LENGTH then
                give back _aa_fail(label + " must contain at most " + to_text(AA_MAX_VECTOR_LENGTH) + " finite numbers")
            end
        end
        if not _aa_is_number_vector(value) then
            give back _aa_fail(label + " must be a non-empty list of finite numbers")
        end
        give back yes
    end
    to _aa_vector(value, label)
        set aa_vec_ok to _aa_checked_vector(value, label)
        if aa_vec_ok is not yes then
            give back aa_vec_ok
        end
        set aa_vec_out to []
        for each aa_vec_item in value
            append("aa_vec_out", aa_vec_item)
        end
        give back aa_vec_out
    end
    to _aa_number(value, label)
        if not _aa_is_finite_number(value) then
            give back _aa_fail(label + " must be a finite number")
        end
        give back value
    end
    to _aa_leaky_scale(value, alpha)
        if alpha > 1 then
            if math.abs(value) > AA_MAX_FINITE / alpha then
                give back nothing
            end
        end
        set aa_ls_product to 0
        try
            set aa_ls_product to alpha * value
        catch problem
            give back nothing
        end
        if not _aa_is_finite_number(aa_ls_product) then
            give back nothing
        end
        if aa_ls_product is 0 then
            give back 0
        end
        give back aa_ls_product
    end
    to _aa_activate_scalar(value, mode, alpha)
        if not _aa_is_finite_number(value) then
            give back _aa_fail("input must be a finite number")
        end
        if mode is "relu" then
            if value > 0 then
                give back value
            end
            give back 0
        end
        if mode is "leaky_relu" then
            set aa_as_alpha to alpha
            if aa_as_alpha is nothing then
                set aa_as_alpha to 0.01
            else
                if not _aa_is_finite_number(aa_as_alpha) then
                    give back _aa_fail("alpha must be a finite number")
                end
                if aa_as_alpha < 0 then
                    give back _aa_fail("alpha must not be negative")
                end
            end
            if value > 0 then
                give back value
            end
            set aa_as_product to _aa_leaky_scale(value, aa_as_alpha)
            if aa_as_product is nothing then
                give back _aa_fail("leaky_relu result is outside the finite number range")
            end
            give back aa_as_product
        end
        if mode is "sigmoid" then
            if value >= 0 then
                set aa_as_z to math.exp(- value)
                give back 1 / (1 + aa_as_z)
            end
            set aa_as_z to math.exp(value)
            give back aa_as_z / (1 + aa_as_z)
        end
        if mode is "tanh" then
            if value is 0 then
                give back 0
            end
            if math.abs(value) < AA_TANH_SERIES_LIMIT then
                give back value - value * value * value / 3
            end
            set aa_as_e to math.exp(- math.abs(value))
            set aa_as_e2 to aa_as_e * aa_as_e
            if value > 0 then
                give back (1 - aa_as_e2) / (1 + aa_as_e2)
            end
            give back (aa_as_e2 - 1) / (1 + aa_as_e2)
        end
        give back _aa_fail("unknown activation mode: " + mode)
    end
    to _aa_activate(value, mode, alpha)
        if is_list(value) then
            set aa_act_ok to _aa_checked_vector(value, "input")
            if aa_act_ok is not yes then
                give back aa_act_ok
            end
            set aa_act_out to []
            for each aa_act_item in value
                append("aa_act_out", _aa_activate_scalar(aa_act_item, mode, alpha))
            end
            give back aa_act_out
        end
        set aa_act_scalar to _aa_number(value, "input")
        give back _aa_activate_scalar(aa_act_scalar, mode, alpha)
    end
    to relu(value)
        give back _aa_activate(value, "relu", 0)
    end
    to leaky_relu(value, alpha)
        set aa_lr_alpha to 0.01
        if alpha is not nothing then
            if not _aa_is_finite_number(alpha) then
                give back _aa_fail("alpha must be a finite number")
            end
            if alpha < 0 then
                give back _aa_fail("alpha must not be negative")
            end
            set aa_lr_alpha to alpha
        end
        give back _aa_activate(value, "leaky_relu", aa_lr_alpha)
    end
    to sigmoid(value)
        give back _aa_activate(value, "sigmoid", 0)
    end
    to tanh(value)
        give back _aa_activate(value, "tanh", 0)
    end
    to softmax(value)
        set aa_sm_ok to _aa_checked_vector(value, "input")
        if aa_sm_ok is not yes then
            give back aa_sm_ok
        end
        set aa_sm_vec to value
        set aa_sm_max to aa_sm_vec[0]
        for each aa_sm_item in aa_sm_vec
            if aa_sm_item > aa_sm_max then
                set aa_sm_max to aa_sm_item
            end
        end
        set aa_sm_exps to []
        set aa_sm_total to 0
        for each aa_sm_item in aa_sm_vec
            set aa_sm_exp to 0
            if aa_sm_item >= aa_sm_max - AA_SOFTMAX_FLOOR then
                set aa_sm_exp to math.exp(aa_sm_item - aa_sm_max)
            end
            append("aa_sm_exps", aa_sm_exp)
            set aa_sm_total to aa_sm_total + aa_sm_exp
        end
        if not _aa_is_finite_number(aa_sm_total) then
            give back _aa_fail("softmax denominator is not finite")
        end
        if aa_sm_total <= 0 then
            give back _aa_fail("softmax denominator must be positive")
        end
        set aa_sm_out to []
        for each aa_sm_exp in aa_sm_exps
            append("aa_sm_out", aa_sm_exp / aa_sm_total)
        end
        give back aa_sm_out
    end
    to argmax(value)
        set aa_am_ok to _aa_checked_vector(value, "input")
        if aa_am_ok is not yes then
            give back aa_am_ok
        end
        set aa_am_vec to value
        set aa_am_best to 0
        set aa_am_index to 1
        while aa_am_index < length(aa_am_vec)
            if aa_am_vec[aa_am_index] > aa_am_vec[aa_am_best] then
                set aa_am_best to aa_am_index
            end
            set aa_am_index to aa_am_index + 1
        end
        give back aa_am_best
    end
    export relu, leaky_relu, sigmoid, tanh, softmax, argmax
end
