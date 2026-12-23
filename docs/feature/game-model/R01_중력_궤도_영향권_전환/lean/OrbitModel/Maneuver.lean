module

public import OrbitModel.Vec

@[expose] public section

namespace OrbitModel

variable {α : Type} [Num α]

/-- 기동 노드: 그 순간 속도에 `dv`를 더한다. -/
def State.impulse (s : State α) (dv : V3 α) : State α := ⟨s.r, s.v + dv⟩

/-- 일정한 가속도 `a`로 `dt` 동안 움직인 뒤의 위치와 속도. -/
def State.accelerate (s : State α) (a : V3 α) (dt : α) : State α :=
  ⟨s.r + dt • s.v + (dt * dt / Num.ofNat 2) • a, s.v + dt • a⟩

/-- 균일 중력 `g`에서 시각 `t0`에 `s`이던 기체가 시각 `node`에 노드를 순간에 끝냈을 때 시각 `t`의 위치와 속도. -/
def nodePath (g : V3 α) (s : State α) (t0 node : α) (dv : V3 α) (t : α) : State α :=
  ((s.accelerate g (node - t0)).impulse dv).accelerate g (t - node)

/-- 균일 중력 `g`에서 시각 `t0`에 `s`이던 기체가 시각 `start`부터 `duration` 동안 일정한 가속도로 `dv`를 냈을 때,
연소가 끝난 뒤 시각 `t`의 위치와 속도. -/
def burnPath (g : V3 α) (s : State α) (t0 start duration : α) (dv : V3 α) (t : α) : State α :=
  let thrust := (Num.ofNat 1 / duration) • dv
  ((s.accelerate g (start - t0)).accelerate (g + thrust) duration).accelerate g
    (t - (start + duration))

end OrbitModel
