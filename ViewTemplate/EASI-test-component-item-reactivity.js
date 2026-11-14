testRunner.component('itemReactivity', {
  templateUrl: '/ViewTemplate/EASI-test-component-item-reactivity/html',
  bindings: {
    item: '=',
    itemCount: '<',
  },
  controller: function controller($scope, transFilter) {
    $scope.language = testRunner.R.language;
    $scope.test = testRunner.R.test;
    $scope.items = testRunner.R.items;
    $scope.focused = false;
    $scope.settings = {};
    $scope.defaultSkipLabel = transFilter('skip');
    $scope.skipLabel = null;
    $scope.placeholderLeft = null;
    $scope.placeholderRight = null;
$scope.reactivity = {
    left: undefined,
    right: undefined
};

    $scope.itemCount = 0;
    $scope.isSrItem = false;
    $scope.srItem = undefined;
    $scope.questionLabel = '';
    $scope.defaultQuestionLabel = 'test_reactivity_input_label';

    let isValid = function () {
      const value = $scope.item?.value;
      if (value === undefined || value === null) {
        console.log('reactivity item is empty');
        return false;
      }
      const { strong, mild } = value;
      if (!Number.isFinite(strong) || !Number.isFinite(mild)) {
        console.log('reactivity value is invalid');
        return false;
      }
      if (!$scope.isSrItem) {
        const reactionTotal = strong + mild;
        const inBounds = strong >= 0 && mild >= 0 && reactionTotal <= $scope.itemCount;
        console.log('this is not an SrItem, inbounds is ', inBounds);
        return strong >= 0 && mild >= 0 && reactionTotal <= $scope.itemCount;
      } else {
        console.log('this is an SrItem, returning true');
        return true;
      }
    };

    let getQuestionLabel = function () {
      if ($scope.item.question === '') {
        return transFilter($scope.defaultQuestionLabel);
      } else {
        return transFilter($scope.item.question);
      }
    };

    let getSkipLabel = function (item) {
      return $scope.settings['skipLabel_' + $scope.language]
        ? $scope.settings['skipLabel_' + $scope.language]
        : $scope.settings.skipLabel
          ? $scope.settings.skipLabel
          : $scope.defaultSkipLabel;
    };

    let getPlaceholderLeft = function (item) {
      return $scope.settings['placeholderLeft_' + $scope.language]
        ? $scope.settings['placeholderLeft_' + $scope.language]
        : transFilter('test_reactivity_label_strong');
    };

    let getPlaceholderRight = function (item) {
      return $scope.settings['placeholderRight_' + $scope.language]
        ? $scope.settings['placeholderRight_' + $scope.language]
        : transFilter('test_reactivity_label_mild');
    };

    // This is gonna handle the value from the SR Options Item
    $scope.handleSrItemChange = async function (changeResult) {
      // if itemvalue = 2 value is { strong: 1, mild: 0}
      // if itemValue = 1 value is { strong: 0, mild: 1}
      // if itemValue = 0 value is { strong: 0, mild: 0}
      switch (changeResult.itemValue) {
        case "2":
          $scope.item.value = { strong: 1, mild: 0 };
          break;
        case "1":
          $scope.item.value = { strong: 0, mild: 1 };
          break;
        case "0":
          $scope.item.value = { strong: 0, mild: 0 };
          break;
      }
    };	
	
    this.$onInit = function () {
      $scope.itemCount = $scope.items.length;
      if ($scope.item === undefined) {
        $scope.item = this.item;
      }
      if ($scope.test.code === 'SR' || $scope.test.code === 'PC') {
        // make a fake options item
        $scope.isSrItem = true;
        if ($scope.item.value !== undefined) {
          const jsonValue = JSON.parse($scope.item.value);
          const { strong, mild } = jsonValue;
          if (strong === "1") {
            itemValue = "2"
          } else if (mild === "1") {
            itemValue = "1"
          } else {
            itemValue = "0"
          } 
        } else {
          itemValue = undefined;
        }
 	       
        $scope.srItem = {
          id: $scope.item.id,
          enabled: $scope.item.enabled,
          type: 'options',
          trait: $scope.item.trait,
          question: getQuestionLabel(),
          question_trans: getQuestionLabel(),
          optionLabel1: 'Strong',
          optionValue1: '2',
          optionLabel2: 'Mild',
          optionValue2: '1',
          optionLabel3: 'None',
          optionValue3: '0',
          value: itemValue,
          skipped: 0,
          optionLabel1_trans: transFilter('Strong'),
          optionLabel2_trans: transFilter('Mild'),
          optionLabel3_trans: transFilter('None'),
          skipped: 0,
          skipReason: '',
          required: true,
          suggestDiscontinue: false,
          canDiscontinue: 0,
        };
      }

      $scope.settings['max'] = $scope.itemCount;
      $scope.settings['min'] = 0;
      $scope.settings['step'] = 1;
try {
    const values = JSON.parse($scope.item.value);

    $scope.reactivity.left = parseFloat(values.strong);
    $scope.reactivity.right = parseFloat(values.mild);

    $scope.item.value = {
        strong: $scope.reactivity.left,
        mild: $scope.reactivity.right
    };
} catch (ex) {
    $scope.item.value = undefined;
}

      $scope.item.isValid = isValid;
      $scope.questionLabel = getQuestionLabel();
      $scope.skipLabel = getSkipLabel($scope.item);
      $scope.placeholderLeft = getPlaceholderLeft($scope.item);
      $scope.placeholderRight = getPlaceholderRight($scope.item);
    };

    $scope.onFocus = function () {
      $scope.focused = true; 
    };

    $scope.onBlur = function () {
      $scope.focused = false;
    };

    $scope.validateTotal = function () {
      console.log('validateTotal', {
        left: $scope.reactivity.left,
        right: $scope.reactivity.right,
        itemCount: $scope.itemCount,
        leftType: typeof $scope.reactivity.left,
        rightType: typeof $scope.reactivity.right,
      });
      if (!Number.isFinite($scope.reactivity.left) || !Number.isFinite($scope.reactivity.right)) {
        return;
      }
      const total = ($scope.reactivity.left ?? 0) + ($scope.reactivity.right ?? 0);
      const valid = total <= $scope.itemCount;

      if (valid === false) {
        $scope.reactivityForm.right.$setValidity('totalExceeded', valid);
        $scope.reactivityForm.left.$setValidity('totalExceeded', valid);
      } else {
        $scope.item.value = { strong: $scope.reactivity.left, mild: $scope.reactivity.right };
      }
    };

    $scope.onSkipChanged = function () {
      if ($scope.item.skipped) {
        $scope.item.value = null;
        $scope.reactivity.left = null;
        $scope.reactivity.right = null;
      }
    };
  },
});
