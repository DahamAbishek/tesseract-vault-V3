"""
A shortest known solution for each level, found by exhaustive search. Tests
replay them, and tools/export_frontend.py uses them to reach late-game
positions that random play rarely would.
"""
from app.core.models import Axis, Direction, InteractMove, Move, RotateMove, StepMove


def _parse(text: str) -> list[Move]:
    """Reads a comma-separated list of "step +x", "turn y 2 cw" / "ccw" and "grab"."""
    moves: list[Move] = []
    for action, *details in (part.split() for part in text.split(",")):
        if action == "step":
            moves.append(StepMove(direction=Direction(details[0])))
        elif action == "turn":
            axis, layer, way = details
            moves.append(RotateMove(axis=Axis(axis), layer_index=int(layer), clockwise=way == "cw"))
        elif action == "grab":
            moves.append(InteractMove())
        else:
            raise ValueError(f"Unknown action: {action}")
    return moves


SOLUTIONS: dict[str, list[Move]] = {
    # Turns the gold's room onto the exit rather than walking there: a legal
    # consequence of the exit belonging to the shell, not to a room.
    "level-01": _parse("step +x, turn y 2 ccw, turn x 0 ccw, step -x, grab"),
    "level-02": _parse(
        "turn x 1 ccw, step -x, turn y 0 cw, turn x 1 cw, step -x, step +y, grab, "
        "step -y, step +x, step +z"
    ),
    # The last move rides a layer onto the exit.
    "level-03": _parse(
        "step +z, step +z, turn z 1 ccw, step -z, step -x, step -y, grab, "
        "step +y, step +x, step +z, turn x 2 ccw"
    ),
    # The key first, then the gold.
    "level-04": _parse(
        "step -y, turn z 2 ccw, turn x 0 cw, step -x, grab, "
        "turn z 1 cw, turn x 1 ccw, step +x, step -y, step -z, grab, "
        "step +z, step +y, step -x"
    ),
}
