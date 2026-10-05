export type ResetPhase =
  | 'idle'
  | 'requesting'
  | 'checking'
  | 'running'
  | 'local_cleanup'
  | 'unconfirmed'
  | 'completed';
@ObservedV2
export class ResetState {
  @Trace phase: ResetPhase = 'idle';
  @Trace notice: string = '';
  @Trace busy: boolean = false;
  @Trace hasIntent: boolean = false;
  @Trace confirmationVisible: boolean = false;
  @Trace requestId: string | null = null;
  @Trace serverPhase: 'stopping' | 'clearing' | null = null;
}
