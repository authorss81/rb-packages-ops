test "mean of the classic eight-value sample is five"
    import stats_descriptive to S
    expect S.mean([2, 4, 4, 4, 5, 5, 7, 9]) to be 5
end
test "mean handles negative and fractional values"
    import stats_descriptive to S
    expect S.mean([-3, 0, 3]) to be 0
    expect S.mean([0.5, 1.5]) to be 1
    expect S.mean([-1.5, -2.5]) to be -2
end
test "mean of a single value is that value"
    import stats_descriptive to S
    expect S.mean([42]) to be 42
    expect S.mean([-7.25]) to be -7.25
end
test "population variance and stddev match the classic sample"
    import stats_descriptive to S
    expect S.variance([2, 4, 4, 4, 5, 5, 7, 9]) to be 4
    expect S.population_variance([2, 4, 4, 4, 5, 5, 7, 9]) to be 4
    expect S.stddev([2, 4, 4, 4, 5, 5, 7, 9]) to be 2
    expect S.population_stddev([2, 4, 4, 4, 5, 5, 7, 9]) to be 2
end
test "sample variance and stddev use the n minus one denominator"
    import stats_descriptive to S
    expect math.abs(S.sample_variance([2, 4, 4, 4, 5, 5, 7, 9]) - 32 / 7) < 0.000000001 to be yes
    expect math.abs(S.sample_stddev([2, 4, 4, 4, 5, 5, 7, 9]) - math.sqrt(32 / 7)) < 0.000000001 to be yes
    expect S.sample_variance([1, 2, 3, 4, 5]) to be 2.5
end
test "variance of a constant sample is zero"
    import stats_descriptive to S
    expect S.variance([7, 7, 7]) to be 0
    expect S.stddev([7, 7, 7]) to be 0
    expect S.sample_variance([7, 7, 7]) to be 0
    expect S.sample_stddev([7, 7, 7]) to be 0
end
test "variance of a single value is zero while sample variance requires two"
    import stats_descriptive to S
    expect S.variance([42]) to be 0
    expect S.stddev([42]) to be 0
    set caught to no
    try
        S.sample_variance([42])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "variance handles negative values and fractions"
    import stats_descriptive to S
    expect S.mean([-1, -2, -3]) to be -2
    expect math.abs(S.variance([-1, -2, -3]) - 2 / 3) < 0.000000001 to be yes
    expect math.abs(S.variance([0.5, 1.5]) - 0.25) < 0.000000001 to be yes
    expect S.stddev([0.5, 1.5]) to be 0.5
end
test "variance stays accurate for a large offset with a small spread"
    import stats_descriptive to S
    expect S.mean([1000000, 1000002]) to be 1000001
    expect math.abs(S.variance([1000000, 1000002]) - 1) < 0.000000001 to be yes
    expect math.abs(S.stddev([1000000, 1000002]) - 1) < 0.000000001 to be yes
    expect S.median([1000000, 1000002]) to be 1000001
end
test "median of an odd-sized sample is the middle value"
    import stats_descriptive to S
    expect S.median([5, 1, 3]) to be 3
    expect S.median([9, 1, 5, 3, 7]) to be 5
    expect S.median([-5, -1, -3]) to be -3
end
test "median of an even-sized sample averages the two middle values"
    import stats_descriptive to S
    expect S.median([1, 2, 3, 4]) to be 2.5
    expect S.median([2, 4, 4, 4, 5, 5, 7, 9]) to be 4.5
    expect S.median([10, 20]) to be 15
end
test "median sorts a copy and leaves the input unchanged"
    import stats_descriptive to S
    set data to [3, 1, 2]
    expect S.median(data) to be 2
    expect data[0] to be 3
    expect data[1] to be 1
    expect data[2] to be 2
end
test "min_max reports both bounds and ignores order"
    import stats_descriptive to S
    set bounds to S.min_max([3, -5, 8, 0, 8])
    expect bounds.min to be -5
    expect bounds.max to be 8
    set negative to S.min_max([-9, -2, -7])
    expect negative.min to be -9
    expect negative.max to be -2
end
test "minimum maximum and value_range agree with min_max"
    import stats_descriptive to S
    set data to [4, -1, 10, 2]
    expect S.minimum(data) to be -1
    expect S.maximum(data) to be 10
    expect S.value_range(data) to be 11
    expect S.value_range([7, 7, 7]) to be 0
end
test "min_max of a single value has equal bounds"
    import stats_descriptive to S
    set bounds to S.min_max([42])
    expect bounds.min to be 42
    expect bounds.max to be 42
end
test "quantile interpolates between sorted neighbours"
    import stats_descriptive to S
    expect S.quantile([1, 2, 3, 4], 0) to be 1
    expect S.quantile([1, 2, 3, 4], 0.25) to be 1.75
    expect S.quantile([1, 2, 3, 4], 0.5) to be 2.5
    expect S.quantile([1, 2, 3, 4], 0.75) to be 3.25
    expect S.quantile([1, 2, 3, 4], 1) to be 4
end
test "quantile handles the classic sample and unsorted input"
    import stats_descriptive to S
    expect S.quantile([2, 4, 4, 4, 5, 5, 7, 9], 0.25) to be 4
    expect S.quantile([2, 4, 4, 4, 5, 5, 7, 9], 0.5) to be 4.5
    expect S.quantile([2, 4, 4, 4, 5, 5, 7, 9], 0.75) to be 5.5
    expect S.quantile([9, 1, 5, 3, 7], 0.25) to be 3
    expect S.quantile([9, 1, 5, 3, 7], 0.75) to be 7
end
test "quantile of a single value is that value for every probability"
    import stats_descriptive to S
    expect S.quantile([42], 0) to be 42
    expect S.quantile([42], 0.5) to be 42
    expect S.quantile([42], 1) to be 42
end
test "percentile maps percentages onto quantiles"
    import stats_descriptive to S
    set data to [2, 4, 4, 4, 5, 5, 7, 9]
    expect S.percentile(data, 0) to be 2
    expect S.percentile(data, 25) to be 4
    expect S.percentile(data, 50) to be 4.5
    expect S.percentile(data, 75) to be 5.5
    expect S.percentile(data, 100) to be 9
end
test "quantiles returns one interpolated value per probability"
    import stats_descriptive to S
    set result to S.quantiles([1, 2, 3, 4], [0, 0.25, 0.5, 0.75, 1])
    expect length(result) to be 5
    expect result[0] to be 1
    expect result[1] to be 1.75
    expect result[2] to be 2.5
    expect result[3] to be 3.25
    expect result[4] to be 4
    expect S.quantiles([5, 1, 3], []) to be []
end
test "summary combines the descriptive measures"
    import stats_descriptive to S
    set stats to S.summary([2, 4, 4, 4, 5, 5, 7, 9])
    expect stats.count to be 8
    expect stats.sum to be 40
    expect stats.mean to be 5
    expect stats.variance to be 4
    expect stats.stddev to be 2
    expect stats.median to be 4.5
    expect stats.min to be 2
    expect stats.max to be 9
    expect stats.range to be 7
end
test "summary of a single value reports zero spread"
    import stats_descriptive to S
    set stats to S.summary([42])
    expect stats.count to be 1
    expect stats.sum to be 42
    expect stats.mean to be 42
    expect stats.variance to be 0
    expect stats.stddev to be 0
    expect stats.median to be 42
    expect stats.min to be 42
    expect stats.max to be 42
    expect stats.range to be 0
end
test "sum_values sums the sample and accepts an empty list"
    import stats_descriptive to S
    expect S.sum_values([1, 2, 3, 4]) to be 10
    expect S.sum_values([-2, 0.5, 1.5]) to be 0
    expect S.sum_values([]) to be 0
end
test "all measures reject an empty sample where a value is required"
    import stats_descriptive to S
    set mean_caught to no
    try
        S.mean([])
    catch problem
        set mean_caught to yes
    end
    set variance_caught to no
    try
        S.variance([])
    catch problem
        set variance_caught to yes
    end
    set stddev_caught to no
    try
        S.stddev([])
    catch problem
        set stddev_caught to yes
    end
    set median_caught to no
    try
        S.median([])
    catch problem
        set median_caught to yes
    end
    set bounds_caught to no
    try
        S.min_max([])
    catch problem
        set bounds_caught to yes
    end
    set quantile_caught to no
    try
        S.quantile([], 0.5)
    catch problem
        set quantile_caught to yes
    end
    set summary_caught to no
    try
        S.summary([])
    catch problem
        set summary_caught to yes
    end
    expect mean_caught to be yes
    expect variance_caught to be yes
    expect stddev_caught to be yes
    expect median_caught to be yes
    expect bounds_caught to be yes
    expect quantile_caught to be yes
    expect summary_caught to be yes
end
test "all measures reject a non-list sample"
    import stats_descriptive to S
    set text_caught to no
    try
        S.mean("1,2,3")
    catch problem
        set text_caught to yes
    end
    set number_caught to no
    try
        S.variance(5)
    catch problem
        set number_caught to yes
    end
    set nothing_caught to no
    try
        S.median(nothing)
    catch problem
        set nothing_caught to yes
    end
    set record_caught to no
    try
        S.min_max({values: [1, 2]})
    catch problem
        set record_caught to yes
    end
    expect text_caught to be yes
    expect number_caught to be yes
    expect nothing_caught to be yes
    expect record_caught to be yes
end
test "measures reject non-numeric members"
    import stats_descriptive to S
    set text_caught to no
    try
        S.mean([1, "2", 3])
    catch problem
        set text_caught to yes
    end
    set nothing_caught to no
    try
        S.variance([1, nothing])
    catch problem
        set nothing_caught to yes
    end
    set list_caught to no
    try
        S.median([1, [2]])
    catch problem
        set list_caught to yes
    end
    set record_caught to no
    try
        S.min_max([1, {x: 2}])
    catch problem
        set record_caught to yes
    end
    set quantile_caught to no
    try
        S.quantile([1, "2"], 0.5)
    catch problem
        set quantile_caught to yes
    end
    set sum_caught to no
    try
        S.sum_values([1, yes])
    catch problem
        set sum_caught to yes
    end
    expect text_caught to be yes
    expect nothing_caught to be yes
    expect list_caught to be yes
    expect record_caught to be yes
    expect quantile_caught to be yes
    expect sum_caught to be yes
end
test "quantile rejects probabilities outside zero to one"
    import stats_descriptive to S
    set low_caught to no
    try
        S.quantile([1, 2, 3], -0.1)
    catch problem
        set low_caught to yes
    end
    set high_caught to no
    try
        S.quantile([1, 2, 3], 1.1)
    catch problem
        set high_caught to yes
    end
    set text_caught to no
    try
        S.quantile([1, 2, 3], "0.5")
    catch problem
        set text_caught to yes
    end
    set nothing_caught to no
    try
        S.quantile([1, 2, 3], nothing)
    catch problem
        set nothing_caught to yes
    end
    expect low_caught to be yes
    expect high_caught to be yes
    expect text_caught to be yes
    expect nothing_caught to be yes
end
test "percentile rejects out-of-range or non-numeric percentages"
    import stats_descriptive to S
    set low_caught to no
    try
        S.percentile([1, 2, 3], -1)
    catch problem
        set low_caught to yes
    end
    set high_caught to no
    try
        S.percentile([1, 2, 3], 100.1)
    catch problem
        set high_caught to yes
    end
    set text_caught to no
    try
        S.percentile([1, 2, 3], "50")
    catch problem
        set text_caught to yes
    end
    expect low_caught to be yes
    expect high_caught to be yes
    expect text_caught to be yes
end
test "quantiles rejects malformed probability lists"
    import stats_descriptive to S
    set not_list_caught to no
    try
        S.quantiles([1, 2, 3], 0.5)
    catch problem
        set not_list_caught to yes
    end
    set bad_member_caught to no
    try
        S.quantiles([1, 2, 3], [0.25, "0.5"])
    catch problem
        set bad_member_caught to yes
    end
    set bad_range_caught to no
    try
        S.quantiles([1, 2, 3], [0.25, 1.5])
    catch problem
        set bad_range_caught to yes
    end
    set empty_values_caught to no
    try
        S.quantiles([], [0.5])
    catch problem
        set empty_values_caught to yes
    end
    expect not_list_caught to be yes
    expect bad_member_caught to be yes
    expect bad_range_caught to be yes
    expect empty_values_caught to be yes
end
test "sample measures reject a single value and empty input"
    import stats_descriptive to S
    set single_variance_caught to no
    try
        S.sample_variance([1])
    catch problem
        set single_variance_caught to yes
    end
    set single_stddev_caught to no
    try
        S.sample_stddev([1])
    catch problem
        set single_stddev_caught to yes
    end
    set empty_caught to no
    try
        S.sample_variance([])
    catch problem
        set empty_caught to yes
    end
    expect single_variance_caught to be yes
    expect single_stddev_caught to be yes
    expect empty_caught to be yes
end
test "measures work together on one realistic data set"
    import stats_descriptive to S
    set data to [12.5, 9, 15.5, 12.5, 18, 7.5, 12.5]
    set stats to S.summary(data)
    expect stats.count to be 7
    expect stats.sum to be 87.5
    expect stats.mean to be 12.5
    expect S.median(data) to be 12.5
    expect S.min_max(data).min to be 7.5
    expect S.min_max(data).max to be 18
    expect S.value_range(data) to be 10.5
    expect S.quantile(data, 0.5) to be 12.5
    expect stats.mean to be S.mean(data)
    expect stats.median to be S.median(data)
end
test "sum and mean are order-independent under cancellation"
    import stats_descriptive to S
    set first to [10000000000000000, 1, -10000000000000000]
    set second to [-10000000000000000, 10000000000000000, 1]
    set third to [1, 10000000000000000, -10000000000000000]
    expect S.sum_values(first) to be 1
    expect S.sum_values(second) to be 1
    expect S.sum_values(third) to be 1
    expect S.mean(first) to be 1 / 3
    expect S.mean(second) to be 1 / 3
    expect S.mean(third) to be 1 / 3
end
test "compensated sums stay exact at the 2^53 boundary"
    import stats_descriptive to S
    set data to [9007199254740992, 9007199254740998, 9007199254740998]
    set reordered to [9007199254740998, 9007199254740992, 9007199254740998]
    expect S.sum_values(data) to be 27021597764222988
    expect S.sum_values(reordered) to be 27021597764222988
    expect S.mean(data) to be 9007199254740996
    expect S.mean(reordered) to be 9007199254740996
    expect S.variance(data) to be 8
    expect S.variance(reordered) to be 8
    expect S.sample_variance(data) to be 12
    expect S.sample_variance(reordered) to be 12
    expect S.summary(data).variance to be 8
end
test "sum survives intermediate overflow when the result is finite"
    import stats_descriptive to S
    set huge to math.pow(10, 308)
    expect S.sum_values([huge, huge, 0 - huge]) to be huge
    expect S.sum_values([0 - huge, 0 - huge, huge, huge]) to be 0
end
test "mean variance and median stay finite for huge constant samples"
    import stats_descriptive to S
    set huge to math.pow(10, 308)
    expect S.mean([huge, huge]) to be huge
    expect S.variance([huge, huge]) to be 0
    expect S.sample_variance([huge, huge]) to be 0
    expect S.stddev([huge, huge]) to be 0
    expect S.sample_stddev([huge, huge]) to be 0
    expect S.median([huge, huge]) to be huge
    expect S.mean([huge, huge, huge]) to be huge
    expect S.variance([huge, huge, huge]) to be 0
    expect S.median([huge, huge, huge]) to be huge
end
test "quantile and percentile interpolate opposite extreme values safely"
    import stats_descriptive to S
    set huge to math.pow(10, 308)
    set half to huge / 2
    set data to [0 - huge, huge]
    expect S.quantile(data, 0) to be 0 - huge
    expect S.quantile(data, 0.25) to be 0 - half
    expect S.quantile(data, 0.5) to be 0
    expect S.quantile(data, 0.75) to be half
    expect S.quantile(data, 1) to be huge
    expect S.percentile(data, 25) to be 0 - half
    expect S.percentile(data, 50) to be 0
    expect S.percentile(data, 75) to be half
end
test "sum preserves low-order terms beside huge cancellation in every order"
    import stats_descriptive to S
    set huge to math.pow(10, 308)
    set tiny to math.pow(10, 0 - 20)
    expect S.sum_values([huge, 0 - huge, tiny]) to be tiny
    expect S.sum_values([tiny, huge, 0 - huge]) to be tiny
    expect S.sum_values([huge, tiny, 0 - huge]) to be tiny
    expect S.sum_values([0 - huge, tiny, huge]) to be tiny
    expect S.sum_values([tiny, 0 - huge, huge]) to be tiny
end
test "sum and mean preserve a unit beside 2^53 cancellation in every order"
    import stats_descriptive to S
    set base to 9007199254740992
    expect S.sum_values([base, 1, 0 - base]) to be 1
    expect S.sum_values([1, base, 0 - base]) to be 1
    expect S.sum_values([base, 0 - base, 1]) to be 1
    expect S.mean([base, 1, 0 - base]) to be 1 / 3
    expect S.mean([1, base, 0 - base]) to be 1 / 3
    expect S.mean([base, 0 - base, 1]) to be 1 / 3
end
test "mean median and quantile stay exact for subnormal samples"
    import stats_descriptive to S
    set tiny to math.pow(2, 0 - 1074)
    set twice to math.pow(2, 0 - 1073)
    expect S.mean([tiny, tiny]) to be tiny
    expect S.mean([tiny, tiny, tiny]) to be tiny
    expect S.median([tiny, tiny]) to be tiny
    expect S.median([tiny, twice]) to be twice
    expect S.quantile([tiny, tiny], 0.5) to be tiny
    expect S.quantile([tiny, twice], 0.5) to be twice
    expect S.quantile([tiny, twice], 0.25) to be tiny
    expect S.percentile([tiny, tiny], 50) to be tiny
    expect S.percentile([tiny, twice], 50) to be twice
end
test "summary reports exact fields for subnormal samples"
    import stats_descriptive to S
    set tiny to math.pow(2, 0 - 1074)
    set twice to math.pow(2, 0 - 1073)
    set sd_constant to S.summary([tiny, tiny])
    expect sd_constant.count to be 2
    expect sd_constant.sum to be twice
    expect sd_constant.mean to be tiny
    expect sd_constant.variance to be 0
    expect sd_constant.stddev to be 0
    expect sd_constant.median to be tiny
    expect sd_constant.min to be tiny
    expect sd_constant.max to be tiny
    expect sd_constant.range to be 0
    set sd_spread to S.summary([tiny, twice])
    expect sd_spread.sum to be tiny + twice
    expect sd_spread.mean to be twice
    expect sd_spread.variance to be 0
    expect sd_spread.stddev to be 0
    expect sd_spread.median to be twice
    expect sd_spread.min to be tiny
    expect sd_spread.max to be twice
    expect sd_spread.range to be tiny
end
test "quantiles with an empty probability list is a no-op"
    import stats_descriptive to S
    expect S.quantiles([], []) to be []
    expect S.quantiles([1, 2, 3], []) to be []
end
test "every measure leaves the caller's sample untouched"
    import stats_descriptive to S
    set data to [9, 1, 5, 3, 7]
    set snapshot to [9, 1, 5, 3, 7]
    set total to S.sum_values(data)
    set average to S.mean(data)
    set spread to S.variance(data)
    set sample_spread to S.sample_stddev(data)
    set middle to S.median(data)
    set bounds to S.min_max(data)
    set width to S.value_range(data)
    set quartile to S.quantile(data, 0.37)
    set scored to S.percentile(data, 62.5)
    set many to S.quantiles(data, [0.1, 0.9])
    set report to S.summary(data)
    expect total to be 25
    expect average to be 5
    expect spread to be 8
    expect sample_spread to be math.sqrt(10)
    expect middle to be 5
    expect bounds.min to be 1
    expect bounds.max to be 9
    expect width to be 8
    expect math.abs(quartile - 3.96) < 0.000000001 to be yes
    expect scored to be 6
    expect math.abs(many[0] - 1.8) < 0.000000001 to be yes
    expect math.abs(many[1] - 8.2) < 0.000000001 to be yes
    expect report.count to be 5
    expect report.sum to be 25
    expect report.mean to be 5
    expect report.variance to be 8
    expect report.stddev to be math.sqrt(8)
    expect report.median to be 5
    expect report.min to be 1
    expect report.max to be 9
    expect report.range to be 8
    expect data to be snapshot
end
test "median averages middle values across zero and negative signs"
    import stats_descriptive to S
    expect S.median([-4, -1, 1, 4]) to be 0
    expect S.median([-3, -2]) to be -2.5
    expect S.median([-2, 2]) to be 0
    expect S.median([-5, -1, -3]) to be -3
end
test "median and quantile handle duplicate runs at exact indexes"
    import stats_descriptive to S
    set data to [10, 20, 20, 40, 50]
    expect S.median(data) to be 20
    expect S.quantile(data, 0.25) to be 20
    expect S.quantile(data, 0.5) to be 20
    expect S.quantile(data, 0.75) to be 40
    expect S.quantile([1, 1, 1, 1], 0.5) to be 1
    expect S.median([1, 2, 2, 3]) to be 2
end
test "percentile accepts fractional percentages"
    import stats_descriptive to S
    set data to [0, 4, 8, 12]
    expect S.percentile(data, 12.5) to be 1.5
    expect S.percentile(data, 37.5) to be 4.5
    expect S.percentile(data, 87.5) to be 10.5
    expect S.percentile(data, 0) to be 0
    expect S.percentile(data, 100) to be 12
end
test "quantiles preserves probability order and duplicates"
    import stats_descriptive to S
    set result to S.quantiles([9, 1, 5, 3, 7], [0.75, 0.25, 0.75, 0])
    expect result[0] to be 7
    expect result[1] to be 3
    expect result[2] to be 7
    expect result[3] to be 1
end
test "variance median and bounds are invariant under reordering"
    import stats_descriptive to S
    set first to [2, 4, 4, 4, 5, 5, 7, 9]
    set second to [9, 2, 7, 4, 5, 4, 5, 4]
    set third to [4, 5, 2, 9, 4, 7, 4, 5]
    expect S.variance(first) to be S.variance(second)
    expect S.variance(second) to be S.variance(third)
    expect S.sample_variance(first) to be S.sample_variance(third)
    expect S.stddev(first) to be S.stddev(third)
    expect S.median(first) to be S.median(second)
    expect S.quantile(first, 0.25) to be S.quantile(third, 0.25)
    expect S.min_max(first).min to be S.min_max(second).min
    expect S.min_max(first).max to be S.min_max(third).max
    expect S.value_range(first) to be S.value_range(second)
end
test "summary handles mixed integers and fractions"
    import stats_descriptive to S
    set stats to S.summary([0.5, 1.5, 2.5, 3.5])
    expect stats.count to be 4
    expect stats.sum to be 8
    expect stats.mean to be 2
    expect stats.variance to be 1.25
    expect stats.stddev to be math.sqrt(1.25)
    expect stats.median to be 2
    expect stats.min to be 0.5
    expect stats.max to be 3.5
    expect stats.range to be 3
end
test "variance stays exact for a small spread at the 2^53 boundary"
    import stats_descriptive to S
    set base to 9007199254740992
    set data to [base, base + 2]
    expect S.variance(data) to be 1
    expect S.sample_variance(data) to be 2
    expect S.stddev(data) to be 1
    expect math.abs(S.sample_stddev(data) - math.sqrt(2)) < 0.000000001 to be yes
    expect S.summary(data).variance to be 1
end
test "variance stays exact for a small spread at a 1e16 offset"
    import stats_descriptive to S
    set offset to math.pow(10, 16)
    set pair to [offset, offset + 2]
    expect S.variance(pair) to be 1
    expect S.sample_variance(pair) to be 2
    expect S.stddev(pair) to be 1
    expect S.summary(pair).variance to be 1
    set quad to [offset, offset, offset + 2, offset + 2]
    expect S.variance(quad) to be 1
    expect math.abs(S.sample_variance(quad) - 4 / 3) < 0.000000001 to be yes
    expect S.stddev(quad) to be 1
    expect S.summary(quad).variance to be 1
end
test "variance stays exact for a representable spread at a 1e20 offset"
    import stats_descriptive to S
    set offset to math.pow(10, 20)
    set step to 32768
    set pair to [offset, offset + step]
    expect S.variance(pair) to be 268435456
    expect S.sample_variance(pair) to be 536870912
    expect S.stddev(pair) to be 16384
    expect S.summary(pair).variance to be 268435456
    set quad to [offset, offset, offset + step, offset + step]
    expect S.variance(quad) to be 268435456
    expect S.stddev(quad) to be 16384
    expect S.summary(quad).variance to be 268435456
end
test "unrepresentable sums ranges and summaries raise"
    import stats_descriptive to S
    set huge to 1.7 * math.pow(10, 308)
    set sum_caught to no
    try
        S.sum_values([huge, huge])
    catch problem
        set sum_caught to yes
    end
    set range_caught to no
    try
        S.value_range([0 - huge, huge])
    catch problem
        set range_caught to yes
    end
    set summary_caught to no
    try
        S.summary([huge, huge])
    catch problem
        set summary_caught to yes
    end
    expect sum_caught to be yes
    expect range_caught to be yes
    expect summary_caught to be yes
end
test "every alias rejects an empty sample"
    import stats_descriptive to S
    set minimum_caught to no
    try
        S.minimum([])
    catch problem
        set minimum_caught to yes
    end
    set maximum_caught to no
    try
        S.maximum([])
    catch problem
        set maximum_caught to yes
    end
    set range_caught to no
    try
        S.value_range([])
    catch problem
        set range_caught to yes
    end
    set population_variance_caught to no
    try
        S.population_variance([])
    catch problem
        set population_variance_caught to yes
    end
    set population_stddev_caught to no
    try
        S.population_stddev([])
    catch problem
        set population_stddev_caught to yes
    end
    set sample_stddev_caught to no
    try
        S.sample_stddev([])
    catch problem
        set sample_stddev_caught to yes
    end
    set percentile_caught to no
    try
        S.percentile([], 50)
    catch problem
        set percentile_caught to yes
    end
    set quantiles_caught to no
    try
        S.quantiles([], [0.5])
    catch problem
        set quantiles_caught to yes
    end
    expect minimum_caught to be yes
    expect maximum_caught to be yes
    expect range_caught to be yes
    expect population_variance_caught to be yes
    expect population_stddev_caught to be yes
    expect sample_stddev_caught to be yes
    expect percentile_caught to be yes
    expect quantiles_caught to be yes
end
test "every alias rejects malformed samples and arguments"
    import stats_descriptive to S
    set minimum_caught to no
    try
        S.minimum([1, nothing])
    catch problem
        set minimum_caught to yes
    end
    set maximum_caught to no
    try
        S.maximum("1,2,3")
    catch problem
        set maximum_caught to yes
    end
    set range_caught to no
    try
        S.value_range({values: [1, 2]})
    catch problem
        set range_caught to yes
    end
    set population_variance_caught to no
    try
        S.population_variance([1, "2"])
    catch problem
        set population_variance_caught to yes
    end
    set population_stddev_caught to no
    try
        S.population_stddev(5)
    catch problem
        set population_stddev_caught to yes
    end
    set sample_stddev_caught to no
    try
        S.sample_stddev([1, yes])
    catch problem
        set sample_stddev_caught to yes
    end
    set percentile_caught to no
    try
        S.percentile([1, "2"], 50)
    catch problem
        set percentile_caught to yes
    end
    set quantiles_caught to no
    try
        S.quantiles([1, "2"], [0.5])
    catch problem
        set quantiles_caught to yes
    end
    expect minimum_caught to be yes
    expect maximum_caught to be yes
    expect range_caught to be yes
    expect population_variance_caught to be yes
    expect population_stddev_caught to be yes
    expect sample_stddev_caught to be yes
    expect percentile_caught to be yes
    expect quantiles_caught to be yes
end
