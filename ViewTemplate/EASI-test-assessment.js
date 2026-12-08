testRunner.controllerProvider.register('assessment', function ($scope, transFilter, $timeout) {
  debugger;
  $scope.items = testRunner.R.items;
  $scope.test = testRunner.R.test;
  $scope.itemsCompleted = 0;
  $scope.groups = [];

  $scope.discontinuing = false;
  $scope.discontinueReason = '';
  $scope.suggestDiscontinueAfterNumber = $scope.test.code === 'BAL' ? 2 : 3;
  $scope.suggestDiscontinueCount = 0;
  $scope.itemDiscontinuedOn = null;
  $scope.resolution = 'submit';

  $scope.testDiscontinueReasons = $scope.test.testDiscontinueReasons
    ? JSON.parse($scope.test.testDiscontinueReasons)
    : [];
  $scope.discontinueReason = $scope.testDiscontinueReasons[0] ?? null;    

  $scope.groupDiscontinueReasons = $scope.test.groupDiscontinueReasons
    ? JSON.parse($scope.test.groupDiscontinueReasons)
    : [];

  $scope.isValid = function (form) {
    if ($scope.items.length === 0) return true;
    if (form && !form.$valid) return false;

    for (let i = 0; i < $scope.items.length; i++) {
      let item = $scope.items[i];
      if (item.required === 1 && item.isValid && !item.isValid()) return false;
    }
    return true;
  };

  // you need to know if they are sequential
  $scope.handleChange = async function (changeResult) {
    if (changeResult.action === 'change') {
      if ($scope.test.code === 'PRI') {
        $scope.handleItemDependency(changeResult.itemId);
      }
      if ($scope.test.suggestDiscontinue) {
        $scope.shouldSuggestDiscontinue(changeResult.itemValue);
      }
      return { focusHandled: false };
    } else {
      // this is discontinue, we got changeResult.itemId and changeResult.reason
      $scope.handleDiscontinue(changeResult.itemId, changeResult.reason);
    }
  };

  // This functionality is specific to one test - it should be expanded to include
  // more granular item change actions
  $scope.handleItemDependency = function (itemId) {
    const item = $scope.items.find((x) => x.id === itemId);
    if (!item || item.extraSettings === undefined) {
      return;
    }
    const extraSettings = JSON.parse(item.extraSettings);
    if (!extraSettings?.zeroDisablesRemaining) {
      return;
    }

    const group = $scope.groups.find((g) => g.groupId === item.groupId);

    const stimulus = group?.stimuli.find((s) => s.stimulusId === item.stimulusId);

    if (!stimulus) return;
    const sourceValue = Number(item.value);
    const itemIndex = stimulus.items.findIndex((x) => x.id === item.id);
    // get the remaining items
    stimulus.items.slice(itemIndex + 1).forEach((target) => {
      if (sourceValue === 0 || sourceValue === 1) {
        target.value = target.type === 'options' ? sourceValue.toString() : Number(sourceValue);
      } else {
        target.value = undefined;
      }
      $scope.setOptionsDisabled(sourceValue, target);
    });
  };

  $scope.setOptionsDisabled = function (sourceValue, item) {
    item.disabledOptions = [];
    switch (sourceValue) {
      case 0:
        // set all options to disabled, value should be 0
        item.disabledOptions = ['0','1', '2', '3', '4', '5'];
        break;
      case 1:
        // set all options to disabled, value should be 1
        item.disabledOptions = ['0','1', '2', '3', '4', '5'];
        break;
      case 2:
      case 3:
        // disable anything that isn't 1 or 2
        item.disabledOptions = ['0','3', '4', '5'];
        break;
      default:
        // set 0 to disabled
        item.disabledOptions = ['0'];
    }
  };

  $scope.shouldSuggestDiscontinue = function () {
    for (let i = 0; i < $scope.groups.length; i++) {
      const group = $scope.groups[i];
      let discontinueCount = 0;
      let haveMessage = false;
      for (let x = 0; x < group.stimuli.length; x++) {
        // look for 3 consecutive 0s in a
        const stimulus = group.stimuli[x];
        if ($scope.advanceDiscontinueCount(stimulus.items[0].value)) {
          discontinueCount++;
        } else {
          discontinueCount = 0;
        }
        if (discontinueCount === $scope.suggestDiscontinueAfterNumber && !haveMessage) {
          stimulus.discontinueMessage = transFilter('test_discontinue_suggestion');
          haveMessage = true;
        } else {
          stimulus.discontinueMessage = null;
        }
      }
    }
    $scope.$applyAsync();
  };

  $scope.advanceDiscontinueCount = function (itemValue) {
    if ($scope.test.code !== 'BAL') {
      if (Number(itemValue) === 0) {
        return true;
      } else {
        return false;
      }
    } else {
      if (Number(itemValue) <= 2) {
        return true;
      } else {
        return false;
      }
    }
  };

  $scope.handleDiscontinue = function (itemId, reason) {
    // Figure out what section I'm in
    $scope.discontinueReason = reason; // label, value
    $scope.discontinuing = true;
    $scope.resolution = 'discontinued';
    const itemIndex = $scope.items.findIndex((x) => x.id === itemId);
    const currentSection = $scope.items[itemIndex].groupId;
    const lastSection = $scope.items[$scope.items.length - 1].groupId;

    $scope.itemDiscontinuedOn = $scope.items[itemIndex].stimulusId;
    // Fill in 0s until the bottom of the test or the bottom of the current group
    $scope.fillInZeros(itemId);
    $scope.$applyAsync();

    // They are just discontinuing a group
    if (currentSection !== lastSection) {
      $scope.discontinuing = false;
    }

    // Focus on the first unaddressed item
    let valid = true;
    i = 0;
    while (valid && i < $scope.items.length) {
      let item = $scope.items[i];
      if (!item.isValid()) {
        valid = false;
        $scope.focusTest(i);
        return;
      }
      i++;
    }
    // everything is valid - focus on the submit button
    $scope.focusTest($scope.items.length);
  };

  $scope.focusTest = function (nextIndex) {
    $timeout(function () {
      let nextElement;

      if (nextIndex === $scope.items.length) {
        // focus the submit button
        nextElement = document.getElementById(`test-submit`);
      } else {
        // focus on the next item
        const nextItem = $scope.items[nextIndex];
        const itemContainer = document.getElementById(`item-${nextItem.id}`);
        nextElement = itemContainer?.querySelector('[tabindex="0"]');
      }
      if (nextElement) {
        nextElement.focus();
      }
    });
  };

  $scope.fillInZeros = function (itemId) {
    const item = $scope.items.find((x) => x.id === itemId);
    // TODO: What if I can't find it
    if (item === undefined) {
      console.log('cant find item!');
    }
    let thisGroup = $scope.groups.find((group) => group.groupId === item.groupId);
    let stimulus = thisGroup.stimuli.find((stim) => stim.stimulusId === item.stimulusId);
    while (stimulus !== undefined) {
      if (stimulus.stimulusCanSkip) {
        stimulus.stimulusSkipped = true;
        stimulus.stimulusSkipReason = $scope.discontinueReason;
        for (let y = 0; y < stimulus.items.length; y++) {
          let item = stimulus.items[y];
          if (item.type !== 'reactivity') {
            item.skipped = true;
            item.skipReason = $scope.discontinueReason;
            if (item.type === 'options') {
              item.value = '0';
            } else {
              item.value = 0;
            }
          }
        }
      }
      stimulus = thisGroup.stimuli.find((stim) => stim.stimulusId > stimulus.stimulusId);
    }
  };

  $scope.getItemResponses = function () {
    let responses = [];
    for (let i = 0; i < $scope.groups.length; i++) {
      const group = $scope.groups[i];
      for (let x = 0; x < group.stimuli.length; x++) {
        const stimulus = group.stimuli[x];
        if (!stimulus.stimulusSkipped || (stimulus.stimulusSkipReason.value === 'exceeded')) {
          $scope.itemsCompleted++;
        }
        for (let y = 0; y < stimulus.items.length; y++) {
          let item = stimulus.items[y];
          let responseValue = null;
          let skipped = false;
          let skipReason = null;
          let itemStatus = null;
          if ($scope.discontinuing) {
            if (item.value !== undefined || item.skipped) {
              // had existing value leave alone
              responseValue = item.skipped ? null : item.value;
              skipped = item.skipped;
              skipReason = item.skipped ? item.skipReason : null;
            } else {
              responseValue = null;
              skipped = 1;
              skipReason = $scope.discontinueReason;
            }
          } else {
            // not discontinuing
            responseValue = item.value;
            if (stimulus.stimulusSkipped !== undefined) {
              skipped = stimulus.stimulusSkipped;
            } else {
              skipped = undefined;
            }
            skipReason = stimulus.stimulusSkipped ? stimulus.stimulusSkipReason : null;
          }

          if (responseValue !== undefined || skipped !== undefined) {
            if (skipped) {
              itemStatus = (skipReason.value === 'exceeded') ? 'imputed' : 'skipped';
            } else {
              itemStatus = 'scored';
            }

            responses.push({
              item_id: item.id,
              value: responseValue,
              skipped: skipped ? 1 : 0,
              skipReason: skipReason,
              status: itemStatus,
            });
          }
        }
      }
    }

    return responses;
  };

  $scope.getTestStatus = function () {
    return {
      resolution: $scope.resolution, // This is either going to be submit or discontinued
      discontinued: $scope.discontinuing,
      discontinueReason: $scope.discontinueReason,
      itemDiscontinuedOn: $scope.itemDiscontinuedOn,
      itemsCompleted: $scope.itemsCompleted,
    };
  };

  testRunner.addExtraControl('itemResponses', function () {
    return $scope.getItemResponses();
  });

  testRunner.addExtraControl('testStatus', function () {
    return $scope.getTestStatus();
  });

  $scope.skipGroup = function (group) {
    group.groupSkipped = !group.groupSkipped;
    group.groupSkipReason = null;
    group.stimuli.forEach((x) => {
      $scope.skipStimulus(x);
    });
  };

  $scope.skipStimulus = function (stimulus) {
    stimulus.stimulusSkipped = !stimulus.stimulusSkipped;
    for (let y = 0; y < stimulus.items.length; y++) {
      let item = stimulus.items[y];
      item.skipped = stimulus.stimulusSkipped;
      item.value = null;
      item.skipReason = null;
    }
  };

  $scope.skipReasonChanged = function (group) {
    const newGroup = { ...group };
    for (let x = 0; x < newGroup.stimuli.length; x++) {
      let stimulus = newGroup.stimuli[x];
      stimulus.stimulusSkipped = newGroup.groupSkipped;
      stimulus.stimulusSkipReason = newGroup.groupSkipReason;
      for (let y = 0; y < stimulus.items.length; y++) {
        let item = stimulus.items[y];
        item.skipReason = newGroup.groupSkipReason;
      }
    }
    group = { ...newGroup };
  };

  // uses stimulusId to get the displayed stimId, if this is an age adjusted test,
  // ensures that numbers are sequential. If this is a praxis test, make stimIds
  // 1B, 2B, 1F, 2F, etc

  $scope.getStimLabel = function (stimulusOrder, trait, type, hideGroup) {
    if ($scope.test.code !== 'SR' && $scope.test.code !== 'PC' && type === 'reactivity') {
      return '';
    }
    if (hideGroup) {
      return '';
    }
    if ($scope.test.compositeGroup !== 'PRAXIS') {
      return String(stimulusOrder) + '.';
    } else {
      return String(stimulusOrder) + trait[0] + '.';
    }
  };

  this.$onInit = function () {
    $scope.hasGroups = $scope.test.hasGroups;
    $scope.allowIncomplete = $scope.test.allowIncomplete;
    let stimulusOrder = 1;
    let groupIndex = 0;
    let lastTrait = null;
    let zeroDisablesRemaining = false;
    let sourceValue;
    const groups = $scope.items.reduce((acc, curr) => {
      let matchingGroup = acc.find((group) => group.groupId === curr.groupId);
      curr.suggestDiscontinue = false;
      curr.canDiscontinue = $scope.test.allowIncomplete;
      if (!matchingGroup) {
        matchingGroup = {
          groupId: curr.groupId,
          groupLabel: curr.groupLabel,
          groupCanSkip: $scope.test.allowIncomplete,
          groupSkipped: false,
          groupSkipReason: null,
          stimuli: [],
          hideGroup: curr.hideGroup === 1,
        };

        acc.push(matchingGroup);
        groupIndex++;
      }

      let matchingStimulus = matchingGroup.stimuli.find(
        (stimulus) => stimulus.stimulusId === curr.stimulusId,
      );

      if (!matchingStimulus) {
        zeroDisablesRemaining = false;
        if ($scope.test.compositeGroup === 'PRAXIS') {
          if (lastTrait !== curr.trait) {
            stimulusOrder = 1;
            lastTrait = curr.trait;
          }
        }
        matchingStimulus = {
          stimulusId: curr.stimulusId,
          stimulusLabel: $scope.getStimLabel(stimulusOrder, curr.trait, curr.type, curr.hideGroup),
          stimulousStemTrans: curr.stem_trans,
          stimulusCanSkip: curr.skippable === 1,
          canDiscontinue: $scope.test.canDiscontinue,
          stimulusSkipped: curr.skipped,
          stimulusSkipReason: (curr.skipReason !== undefined) ? JSON.parse(curr.skipReason) : undefined,
          discontinueMessage: null,
          items: [],
        };
        matchingGroup.stimuli.push(matchingStimulus);
        if (!curr.hideGroup) {
          stimulusOrder++;
        }

      } else {
        if (zeroDisablesRemaining) {
          $scope.setOptionsDisabled(sourceValue, curr);
        }
      }
      // if curr has in extraSettings - "zeroDisablesRemaining"
      if (curr.skipReason && curr.skipReason !== null) {
        curr.skipReason = JSON.parse(curr.skipReason)
      }
      matchingStimulus.items.push(curr);
      try {
        const extraSettings = JSON.parse(curr.extraSettings);
        zeroDisablesRemaining = extraSettings?.zeroDisablesRemaining === "true";
        } catch(e) {
        }
      // This means check the value and set the correct items to disabled following this one
      if (zeroDisablesRemaining) {
        sourceValue = curr?.value;
      }

      return acc;
    }, []);

    $scope.groups = [...groups];
  };
});
