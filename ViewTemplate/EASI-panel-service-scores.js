testRunner.service('scores', function(api) {
  this.fetch = function(query = {}) {
    return api.action('fetchScores', query);
  }
  
  this.fetchSession = function(query = {}) {
    return api.action('fetchSessionScores', query);
  }
  
  this.buildScoresObjectArray = function(scoresCollection, allTests = null) {
      const tests = new Map();

      scoresCollection.forEach((score) => {
        const key = `${score.testCode}-${score.session_id}`;
        if (!tests.has(key)) {
          tests.set(key, {
            testCode: score.testCode,
            testIteration: score.testIteration,
            testTitle: score.testTitle,
            testTitleTrans: score.testTitle_trans,
            scorableStimItems: score.scorableStimItems,
            sessionId: score.session_id,
            itemsCompleted: score.itemsCompleted ?? null,
            scores: [],
          });
        }

        const test = tests.get(key);

        // "Ocular Motor - Z Score" -> "Ocular Motor", "Z Score"
        // "Percentile" -> "", "Percentile"
        const name = score.name.trim();
        const separator = name.lastIndexOf(' - ');

        const groupName = separator >= 0 ? name.substring(0, separator) : '';

        const scoreType = separator >= 0 ? name.substring(separator + 3) : name;

        let group = test.scores.find((s) => s.scoreName === groupName);

        if (!group) {
          group = {
            scoreName: groupName,
            zScore: null,
            rawScore: null,
            percentile: null,
            measure: null,
          };

          test.scores.push(group);
        }

        switch (scoreType.toLowerCase()) {
          case 'z score':
            group.zScore = score.value;
            break;

          case 'raw score':
            group.rawScore = score.value;
            break;

          case 'percentile':
            group.percentile = score.value;
            break;

          case 'measure':
            group.measure = score.value;
            break;
        }
      });

      const scoresArray = Array.from(tests.values());
      if (allTests !== null) {      
        const testOrder = new Map(
          allTests.map(test => [test.code, test.orderIndex])
        )      
        scoresArray.sort((a, b) =>
          (testOrder.get(a.testCode) ?? Infinity) -
          (testOrder.get(b.testCode) ?? Infinity)
        );
      }
      return scoresArray;
    }  
});
