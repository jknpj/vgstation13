import { Box } from 'tgui-core/components';

export const ComponentSprite = (props: { id: string }) => (
  <span
    className={`clockworkslab32x32 ${props.id}`}
    style={{ verticalAlign: 'middle' }}
  />
);

export const CostIcons = (props: { costs: Record<string, number> }) => {
  const entries = Object.entries(props.costs || {}).filter(
    ([, count]) => count > 0,
  );
  if (!entries.length) {
    return <span>none</span>;
  }
  return (
    <>
      {entries.flatMap(([id, count]) =>
        Array.from({ length: Math.max(0, count) }, (_, index) => (
          <ComponentSprite key={`${id}-${index}`} id={id} />
        )),
      )}
    </>
  );
};

export const PipRow = (props: { value: number; capacity: number }) => {
  const capacity = Math.max(0, props.capacity);
  const value = Math.max(0, props.value);
  return (
    <Box inline>
      {Array.from({ length: capacity }, (_, index) => (
        <span
          key={index}
          style={{
            display: 'inline-block',
            width: '8px',
            height: '8px',
            marginRight: '2px',
            backgroundColor: index < value ? '#A97F1B' : '#2a2418',
            border: '1px solid #5a4a1a',
          }}
        />
      ))}
    </Box>
  );
};

export const ProgressBar = (props: { value: number }) => {
  const fraction = Math.max(0, Math.min(1, props.value || 0));
  return (
    <div
      style={{
        width: '100%',
        height: '8px',
        backgroundColor: '#2a2418',
        border: '1px solid #5a4a1a',
      }}
    >
      <div
        style={{
          width: `${Math.round(fraction * 100)}%`,
          height: '100%',
          backgroundColor: '#A97F1B',
        }}
      />
    </div>
  );
};
