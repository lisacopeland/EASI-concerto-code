testRunner.filter('formatJson', function() {
    return function(value) {
        if (!value) return value;

        try {
            var obj = angular.isString(value)
                ? JSON.parse(value)
                : value;

            if (!angular.isObject(obj) || angular.isArray(obj)) {
                return value;
            }

            return Object.keys(obj)
                .map(function(key) {
                    return key + ': ' + obj[key];
                })
                .join(', ');

        } catch (e) {
            return value;
        }
    };
});
