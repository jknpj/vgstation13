import { Box, Flex, Icon, Section } from 'tgui-core/components';

import { useBackend } from '../../backend';
import { PipRow, ProgressBar } from './common';
import { type Data, TIER_NAMES } from './types';

const BAR_LABELS: Record<string, string> = {
  caches: 'Caches',
  cv: 'Construction',
  obelisks: 'Obelisks',
  machines: 'Powered machines',
};

const RECORD_PIP_MAX = 10;

const RecordPips = (props: { label: string; value: number }) => (
  <Flex align="center" mb={1}>
    <Flex.Item width="120px">{props.label}</Flex.Item>
    <Flex.Item grow basis={0}>
      <PipRow
        value={Math.min(props.value, RECORD_PIP_MAX)}
        capacity={RECORD_PIP_MAX}
      />
    </Flex.Item>
  </Flex>
);

export const RecordsTab = () => {
  const { data } = useBackend<Data>();
  const { objectives, ark, tier, tier_progress, records } = data;
  const nextTier = TIER_NAMES[tier + 1] || null;
  return (
    <>
      {!!ark && (
        <Section title="The Ark">
          <Box color="average">{ark}</Box>
        </Section>
      )}
      <Section title="Objectives">
        {!objectives.length && (
          <Box italic color="label">
            The objectives of the cult will be revealed soon.
          </Box>
        )}
        {objectives.map((objective, index) => (
          <Flex key={index} align="center" mb={1}>
            <Flex.Item mr={1}>
              <Icon
                name={objective.done ? 'check' : 'hourglass-half'}
                color={objective.done ? 'good' : 'label'}
              />
            </Flex.Item>
            <Flex.Item>{objective.text}</Flex.Item>
          </Flex>
        ))}
      </Section>
      <Section title={nextTier ? `Next tier: ${nextTier}` : 'Final tier'}>
        {tier_progress.map((bar) => (
          <Flex key={bar.key} align="center" mb={1}>
            <Flex.Item width="120px">
              {BAR_LABELS[bar.key] || bar.key}
            </Flex.Item>
            <Flex.Item grow basis={0}>
              <ProgressBar value={bar.progress} />
            </Flex.Item>
          </Flex>
        ))}
        {!tier_progress.length && (
          <Box italic color="label">
            Nothing stands between the cult and Ratvar&apos;s judgement.
          </Box>
        )}
      </Section>
      <Section title="Records">
        <RecordPips label="Caches" value={records.caches || 0} />
        <RecordPips label="Daemons" value={records.daemons || 0} />
        <Flex align="center">
          <Flex.Item width="120px">Construction</Flex.Item>
          <Flex.Item grow basis={0}>
            <ProgressBar value={records.cv_progress || 0} />
          </Flex.Item>
        </Flex>
      </Section>
    </>
  );
};
