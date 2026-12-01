/**
 * A data source that accepts settings from the component's configuration.
 *
 * Implement this instead of GraphSource when an administrator should be able to
 * change what the graph contains from Lightning App Builder rather than by
 * editing Apex. The single-argument getGraph inherited from GraphSource still
 * has to work: it runs when the component supplies no settings.
 *
 * Read the settings you understand and ignore the rest, so that one component
 * configuration can drive more than one kind of source.
 */
global interface ConfigurableGraphSource extends GraphSource {
    GraphPayload getGraph(Id recordId, GraphSettings settings);
}
