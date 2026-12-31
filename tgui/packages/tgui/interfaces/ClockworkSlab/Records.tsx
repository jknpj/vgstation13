import { Box, Flex, Icon, ProgressBar, Section } from 'tgui-core/components';

import { useBackend } from '../../backend';
import { PipRow } from './common';
import { type Data, TIER_NAMES } from './types';

const BAR_LABELS: Record<string, string> = {
  caches: 'Caches',
  cv: 'Construction',
  obelisks: 'Obelisks',
  machines: 'Powered machines',
};

const RECORD_PIP_MAX = 10;
const CONVERSION_PIP_MAX = 10;
const HARVEST_PIP_MAX = 2;

const RecordPips = (props: {
  label: string;
  value: number;
  capacity?: number;
}) => {
  const capacity = props.capacity || RECORD_PIP_MAX;
  return (
    <Flex align="center" mb={1}>
      <Flex.Item width="120px">{props.label}</Flex.Item>
      <Flex.Item grow basis={0}>
        <PipRow
          value={Math.min(props.value, capacity)}
          capacity={capacity}
        />
      </Flex.Item>
    </Flex>
  );
};

export const RecordsTab = () => {
  const { data } = useBackend<Data>();
  const { objectives, ark, schism, tier, tier_progress, records } = data;
  const nextTier = TIER_NAMES[tier + 1] || null;
  return (
    <>
      {!!ark && (
        <Section title="The Ark">
          <Box color="average">{ark}</Box>
        </Section>
      )}
      {!!schism && (
        <Section title="Schism">
          <Box color="average">{schism}</Box>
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
              <ProgressBar value={bar.progress || 0} empty />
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
        <RecordPips
          label="Conversions"
          value={records.conversions || 0}
          capacity={CONVERSION_PIP_MAX}
        />
        <RecordPips
          label="Harvests"
          value={records.harvests || 0}
          capacity={HARVEST_PIP_MAX}
        />
        <RecordPips label="Caches" value={records.caches || 0} />
        <RecordPips label="Daemons" value={records.daemons || 0} />
        <Flex align="center">
          <Flex.Item width="120px">Construction</Flex.Item>
          <Flex.Item grow basis={0}>
            <ProgressBar value={records.cv_progress || 0} empty />
          </Flex.Item>
        </Flex>
      </Section>
    </>
  );
};
