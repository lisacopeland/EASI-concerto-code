testRunner.controllerProvider.register(
  'assessment',
  function ($scope, $mdDialog, transFilter, $timeout) {
    debugger;
    $scope.items = testRunner.R.items;
    $scope.test = testRunner.R.test;
    $scope.groups = [];
    $scope.discontinueReason = "Item exceeded the child's ability";
    $scope.discontinuing = false;
    $scope.testDiscontinueReason = '';
    $scope.suggestDiscontinueAfterNumber = $scope.test.code === 'BAL' ? 2 : 3;
    $scope.suggestDiscontinueCount = 0;
    $scope.itemDiscontinuedOn = null;
    $scope.resolution = 'submit';

    /*     $scope.itemSkipReasons = $scope.test.itemSkipReasons
      ? JSON.parse($scope.test.itemSkipReasons)
      : []; */

    $scope.testDiscontinueReasons = $scope.test.testDiscontinueReasons
      ? JSON.parse($scope.test.testDiscontinueReasons)
      : [];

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
      console.log('Child returned:', changeResult);
      if (changeResult.action === 'change') {
        if ($scope.test.suggestDiscontinue) {
          const advanceCount = $scope.advanceDiscontinueCount(changeResult.itemValue);
          if (advanceCount) {
            $scope.suggestDiscontinueCount++;
          } else {
            return { focusHandled: false };
          }
          if ($scope.suggestDiscontinueCount === $scope.suggestDiscontinueAfterNumber) {
            const item = $scope.items.find((x) => (x.id === changeResult.itemId));
            const group = $scope.groups.find((x) => x.groupId === item.groupId);
            const stimulusIndex = group.stimuli.findIndex((x) => x.stimulusId === item.stimulusId);
            group.stimuli[stimulusIndex] = {...group.stimuli[stimulusIndex], discontinueMessage: 'hey man - you might wanna stop' }
            $scope.$applyAsync();
            return { focusHandled: false };
          }
        } else {
          return { focusHandled: false };
        }
      } else {
        // this is discontinue, we got changeResult.itemId and changeResult.reason
        $scope.handleDiscontinue(changeResult.itemId, changeResult.reason);
      }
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
      $scope.testDiscontinueReason = reason;
      $scope.discontinuing = true;
      $scope.resolution = 'discontinued';
      // Fill in 0s
      const itemIndex = $scope.items.findIndex((x) => x.id === itemId);
      let i = 0;
      let emptyItem = null;
      // Figure out if a prior item has not been addressed
      while (i < itemIndex && emptyItem === null) {
        if ($scope.items[i].value === undefined || !$scope.items[i].skipped) {
          emptyItem = $scope.items[i];
        }
        i++;
      }
      // Fill in 0s until the bottom of the test or the bottom of the current group
      let nextIndex = $scope.fillInZeros(itemId);
      $scope.$applyAsync();
      if ($scope.test.hasGroups) {
      $scope.focusTest(nextIndex);
      return;
      }


        if (emptyItem !== null) {
          console.log(
            'you are trying to discontinue but there are unaddressed items before this point',
          );
          // Focus on the first unaddressed item
          nextIndex = $scope.items.findindex((x) => x.id === emptyItem.id);
          $scope.focusTest(nextIndex);
          return;
        } else {
                $scope.itemDiscontinuedOn = itemId;
        $scope.submitView("next");
        }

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
          nextElement = document.getElementById(`item-${nextItem.id}`);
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
      let nextIndex = $scope.items.length;
      const currentGroupId = item.groupId;
      const currentIndex = $scope.items.findIndex((x) => x.id === itemId);
      for (let i = currentIndex + 1; i < $scope.items.length; i++) {
        if ($scope.test.hasGroups && $scope.items[i].groupId !== currentGroupId) {
          break;
        }
        if ($scope.items[i].type === 'options') {
          $scope.items[i].value = '0';
        } else {
          $scope.items[i].value = 0;
        }
        nextIndex = i;
      }
      return nextIndex;
    };

    $scope.getItemResponses = function () {
      let responses = [];
      for (let i = 0; i < $scope.groups.length; i++) {
        const group = $scope.groups[i];
        for (let x = 0; x < group.stimuli.length; x++) {
          const stimulus = group.stimuli[x];
          for (let y = 0; y < stimulus.items.length; y++) {
            let item = stimulus.items[y];
            let responseValue = null;
            let skipped = false;
            let skipReason = null;
            if ($scope.discontinuing) {
              if (item.value !== undefined || item.skipped) {
                // had existing value leave alone
                responseValue = item.skipped ? null : item.value;
                skipped = item.skipped;
                skipReason = item.skipped ? item.skipReason : null;
              } else {
                responseValue = null;
                skipped = true;
                skipReason = $scope.testDiscontinueReason;
              }
            } else {
              // not discontinuing
              if (item.type !== 'reactivity') {
                responseValue = item.value;
                if (stimulus.stimulusSkipped !== undefined) {
                  skipped = stimulus.stimulusSkipped ? 1 : 0;
                } else {
                  skipped = undefined;
                }
                skipReason = stimulus.stimulusSkipped ? stimulus.stimulusSkipReason : null;
              } else {
                if (item.value.option === 'Not scored') {
                  skipped = true;
                  skipReason = 'Skipped Reactivity';
                } else {
                  skipped = undefined;
                  responseValue = JSON.stringify(item.value);
                }
              }
            }

            if (responseValue !== undefined || skipped !== undefined) {
              responses.push({
                item_id: item.id,
                value: responseValue,
                skipped: skipped,
                skipReason: skipReason,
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
        discontinueReason: $scope.testDiscontinueReason,
        itemDiscontinuedOn: $scope.itemDiscontinuedOn,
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
      /*       group.stimuli.forEach((x) => {
        $scope.skipStimulus(x);
      }); */
    };

    $scope.skipStimulus = function (stimulus) {
      /*       const newStim = [...stimulus];
      newStim.stimulusSkipped = !newStim.stimulusSkipped;
      for (let y = 0; y < newStim.items.length; y++) {
        let item = newStim.items[y];
        item.skipped = stimulus.stimulusSkipped;
        item.value = null;
        item.skipReason = null;
      } */
    };

    $scope.openDiscontinueDialog = async function () {
      try {
        const reason = await $mdDialog.show({
          controller: DialogDiscontinueTestController,
          locals: {
            testDiscontinueReasons: $scope.testDiscontinueReasons,
          },

          templateUrl: '/ViewTemplate/EASI-test-discontinue-dialog/html',
          clickOutsideToClose: true,
        });
        console.log('reason was ', reason);
        $scope.handleDiscontinue(reason);
        // If the user presses discontinue - you need to either be done with section or the test
      } catch (error) {
        // User clicked Cancel
        console.log('not discontinuing');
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

    this.$onInit = function () {
      $scope.hasGroups = $scope.test.hasGroups;
      $scope.allowIncomplete = $scope.test.allowIncomplete;

      let groupIndex = 0;
      const groups = $scope.items.reduce((acc, curr) => {
        let matchingGroup = acc.find((group) => group.groupId === curr.groupId);
        curr.suggestDiscontinue = false;
        curr.canDiscontinue = $scope.test.allowIncomplete;
        if (!matchingGroup) {
          matchingGroup = {
            groupId: curr.groupId,
            groupLabel: curr.groupLabel,
            groupCanSkip: true,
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
          matchingStimulus = {
            stimulusId: curr.stimulusId,
            stimulousStemTrans: curr.stem_trans,
            stimulusCanSkip: curr.skippable === 1,
            canDiscontinue: $scope.test.canDiscontinue,
            stimulusSkipped: undefined,
            stimulusSkipReason: null,
            discontinueMessage: null,
            items: [],
          };

          matchingGroup.stimuli.push(matchingStimulus);
        }

        matchingStimulus.items.push(curr);

        return acc;
      }, []);

      $scope.groups = [...groups];
    };
  },
);
