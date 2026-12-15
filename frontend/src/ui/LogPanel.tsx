import { useVaultStore } from '../state/useVaultStore'

/** Key to the symbols in the scene, then what happened recently. */
export function LogPanel() {
  const log = useVaultStore((s) => s.log)

  return (
    <section className="panel log-panel" aria-label="Legend and events">
      <ul className="legend">
        <li><span className="symbol">▼</span> You</li>
        <li><span className="symbol gold">◆</span> Gold</li>
        <li><span className="symbol key">⚷</span> Key, opens the padlock</li>
        <li><span className="symbol unaware">○</span> Guard, unaware</li>
        <li><span className="symbol suspicious">▲</span> Guard, suspicious</li>
        <li><span className="symbol alerted">!</span> Guard, alerted</li>
        <li><span className="swatch usable" /> Door you can use now</li>
        <li><span className="swatch passage" /> Open door</li>
        <li><span className="swatch shut">✕</span> Shut door</li>
        <li><span className="swatch watched" /> Room a guard can see</li>
      </ul>
      <ol className="log" aria-live="polite">
        {log.slice(0, 3).map((entry) => (
          <li key={entry.id}>{entry.text}</li>
        ))}
      </ol>
    </section>
  )
}
