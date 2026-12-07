import { describe, expect, test } from 'vitest';
import { renderingTest } from 'ember-vitest';
import { render } from '@ember/test-helpers';
import {
  codeOf,
  labelledOption,
  selectedOptionComponent,
  type LabelledOption,
} from '#src/utils/select-option.gts';
import { TestApp } from '../app.ts';

// @lat: [[frontend/shared-front#Plomberie power-select partagée]]
describe('Util | select-option', function () {
  test('labelledOption stringifies to its label (power-select renders String(option))', () => {
    const option = labelledOption('in_progress', 'En cours');

    expect(String(option)).toBe('En cours');
    expect(option.value).toBe('in_progress');
  });

  test('codeOf accepts the stored code, the option object, or nothing', () => {
    expect(codeOf('in_progress')).toBe('in_progress');
    expect(codeOf(labelledOption('resolved', 'Résolu'))).toBe('resolved');
    expect(codeOf({ value: 42 })).toBe('42');
    expect(codeOf(null)).toBe('');
    expect(codeOf(undefined)).toBe('');
    expect(codeOf({ label: 'no value' })).toBe('');
  });

  // eslint-disable-next-line no-empty-pattern
  renderingTest.override({ app: ({}, use) => use(TestApp) });

  renderingTest(
    'selectedOptionComponent resolves the label from the live options list',
    async function () {
      let options: LabelledOption[] = [labelledOption('a', 'Alpha')];
      const Trigger = selectedOptionComponent(() => options);

      await render(<template><Trigger @selected="a" /></template>);
      expect(document.body.textContent).toContain('Alpha');

      // The list is read by reference: a later list is honoured.
      options = [labelledOption('b', 'Bravo')];
      await render(<template><Trigger @selected="b" /></template>);
      expect(document.body.textContent).toContain('Bravo');
    }
  );

  renderingTest(
    'selectedOptionComponent falls back to the code outside the list, and to empty without a selection',
    async function () {
      const Trigger = selectedOptionComponent(() => [
        labelledOption('a', 'Alpha'),
      ]);

      await render(
        <template>
          <Trigger @selected="legacy_code" data-test-unknown />
          <Trigger @selected={{null}} data-test-empty />
        </template>
      );

      expect(
        document.querySelector('[data-test-unknown]')?.textContent?.trim()
      ).toBe('legacy_code');
      expect(
        document.querySelector('[data-test-empty]')?.textContent?.trim()
      ).toBe('');
    }
  );
});
