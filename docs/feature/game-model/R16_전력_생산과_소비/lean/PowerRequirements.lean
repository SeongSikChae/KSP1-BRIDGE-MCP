/-
R16 전력 생산과 소비 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `PowerModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는 것은 증명하지
않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 같은 정리가
`PowerModel`에 요구사항 ID가 아닌 이름으로 있다.
-/
import PowerModel

open PowerModel OrbitModel ResourceModel

/-- `R16-R3`: 원 궤도의 기체는 한 바퀴에 한 번, 꼭 `shadowTime`만큼 이어서 그림자에 있고, 그 시간은 태양이 궤도면에 있을 때
가장 길다. -/
theorem «R16-R3» :
    (∀ (o : Ring) (bodyRadius : ℝ) (sunward : V3 ℝ), o.IsSound → 0 < bodyRadius →
      bodyRadius < o.radius → sunward.dot sunward = 1 →
      ∃ enter, ∀ t, enter ≤ t → t < enter + o.period →
        (o.IsDark bodyRadius sunward t ↔
          enter < t ∧ t < enter + shadowTime bodyRadius o.radius o.period (o.sunRise sunward))) ∧
    ∀ bodyRadius ringRadius period sunRise : ℝ, 0 < period → 0 < bodyRadius →
      bodyRadius < ringRadius →
      shadowTime bodyRadius ringRadius period sunRise ≤
        shadowTime bodyRadius ringRadius period 0 :=
  ⟨fun o b s ho hb hr hs => dark_window o b s ho hb hr hs,
    fun b r p x hp hb hr => shadow_longest b r p x hp hb hr⟩

/-- `R16-R4`: 그림자에 든 프레임마다 장치들이 저마다의 차례로 `rates`만큼 쓰고 만들지 않으면, 내내 요구한 만큼 받는 것은 처음에
든 양이 소비의 합 × 그림자 시간 이상인 것과 같다. `frames`는 프레임의 길이와 그 프레임에 장치들이 도는 차례다. -/
theorem «R16-R4» : ∀ (s : Supply) (rates : List (Exchange ℝ))
    (frames : List (ℝ × List (Exchange ℝ))) (tanks : List (Tank ℝ)), (∀ r ∈ rates, 0 ≤ r.amount) →
    (∀ f ∈ frames, 0 ≤ f.1 ∧ f.2.Perm rates) → IsStocked tanks →
    (IsMet s (frames.flatMap fun f => f.2.map (·.over f.1)) tanks ↔
      (rates.map (·.amount)).sum * (frames.map (·.1)).sum ≤ s.stored tanks) :=
  fun s rates frames tanks hr hf h => shadow_met_iff s rates hr frames hf tanks h

/-- `R16-R8`: 채우면 배터리에 늘어난 양은 만든 양과 빈 자리 가운데 작은 쪽이고, 배터리마다 든 양은 줄지 않고 용량을 넘지
않는다. -/
theorem «R16-R8» : ∀ (s : Supply) (made : ℝ) (tanks : List (Tank ℝ)), 0 ≤ made → IsWithin tanks →
    s.stored (fill s made tanks) - s.stored tanks = min made (vacant s tanks) ∧
      List.Forall₂
        (fun before after => before.amount ≤ after.amount ∧ after.amount ≤ before.capacity)
        tanks (fill s made tanks) :=
  fun s made tanks hm h => ⟨stored_fill s made hm tanks h, fill_between s made hm tanks h⟩

/-- `R16-R12`: 한 프레임에 장치마다의 양이 차례에 따라 달라지지 않고, 쓰는 양(음수)의 합이 든 양 이하이고 만드는 양(양수)의
합이 빈 자리 이하이면, 어떤 차례로 하든 남는 양은 처음 양에 모두 더한 것이다. -/
theorem «R16-R12» : ∀ (s : Supply) (exchanges order : List (Exchange ℝ)) (tanks : List (Tank ℝ)),
    IsWithin tanks → order.Perm exchanges →
    (exchanges.map fun e => max (-e.amount) 0).sum ≤ s.stored tanks →
    (exchanges.map fun e => max e.amount 0).sum ≤ vacant s tanks →
    s.stored (changeEach s order tanks) = s.stored tanks + (exchanges.map (·.amount)).sum :=
  fun s _ order tanks h hp used made => by
    rw [stored_changes s order tanks h ((hp.map _).sum_eq.trans_le used)
      ((hp.map _).sum_eq.trans_le made), (hp.map _).sum_eq]
