import 'package:flutter/material.dart';
import 'package:flutter_motion_studio/flutter_motion_studio.dart';

import 'demo_kit.dart';
import 'entry.dart';

const _c = MotionCategory.authentication;

final List<MotionEntry> authenticationEntries = [
  MotionEntry(
    id: 'login-entrance',
    name: 'Login entrance',
    component: 'StaggeredEntrance',
    file: 'staggered_entrance',
    category: _c,
    complexity: Complexity.simple,
    technique: Technique.explicit,
    summary:
        'Form rows rise into place one after another, so a sign-in screen assembles itself in reading order.',
    approach:
        'One AnimationController covers the whole sequence. Each row reads it through an Interval offset by the stagger, then applies a fade, a short rise and a slight scale. The easing starts fast and settles slowly, which keeps the last row from feeling late.',
    apis: ['AnimationController', 'Interval', 'FadeTransition', 'Transform'],
    performance:
        'One ticker regardless of row count. Children are passed through untouched, so only transforms and opacity change per frame.',
    accessibility:
        'With reduced motion the rows only fade; nothing travels. Focus order follows the column from the first frame.',
    replayOnTune: true,
    curve: MotionCurves.enter,
    curveName: 'MotionCurves.enter',
    keywords: ['sign in', 'stagger', 'form'],
    knobs: const [
      RangeKnob.ms('duration', 'Row duration', 700, max: 1600),
      RangeKnob.ms('stagger', 'Stagger', 70, min: 0, max: 240),
      RangeKnob('rise', 'Rise', 32, min: 0, max: 90, unit: ' px'),
    ],
    demo: (context, k) => StaggeredEntrance(
      itemDuration: k.ms('duration'),
      stagger: k.ms('stagger'),
      offset: Offset(0, k.number('rise')),
      children: [
        const Text(
          'Welcome back',
          style: TextStyle(
            fontSize: 32,
            letterSpacing: -1,
            height: 1.1,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Pick up where you left off.',
          style: TextStyle(
            fontSize: 15,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 22),
        const PlainField('Email', icon: Icons.alternate_email_rounded),
        const SizedBox(height: 10),
        const PlainField(
          'Password',
          icon: Icons.lock_outline_rounded,
          obscure: true,
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () {},
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Text('Sign in'),
        ),
        const SizedBox(height: 6),
        TextButton(onPressed: () {}, child: const Text('Forgot password?')),
      ],
    ),
    code: (k) =>
        '''
StaggeredEntrance(
  itemDuration: ${k.msCode('duration')},
  stagger: ${k.msCode('stagger')},
  offset: const Offset(0, ${k.numCode('rise')}),
  children: [
    Text('Welcome back', style: Theme.of(context).textTheme.headlineMedium),
    const TextField(decoration: InputDecoration(hintText: 'Email')),
    const TextField(decoration: InputDecoration(hintText: 'Password')),
    FilledButton(onPressed: () {}, child: const Text('Sign in')),
  ],
)''',
    script: (s) => s.wait(2000),
  ),
  MotionEntry(
    id: 'signup-transition',
    name: 'Login to sign-up morph',
    component: 'AuthModeMorph',
    file: 'auth_mode_morph',
    category: _c,
    complexity: Complexity.intermediate,
    technique: Technique.implicit,
    summary:
        'One form reshapes between sign-in and sign-up. Shared fields stay put, so typed text survives the switch.',
    approach:
        'Extra fields live in the tree at all times and unfold through a height factor driven by TweenAnimationBuilder. The selector thumb, button label and fields share one duration and curve, so the whole form reads as a single movement.',
    apis: [
      'TweenAnimationBuilder',
      'AnimatedAlign',
      'AnimatedSwitcher',
      'Align.heightFactor',
    ],
    performance:
        'The unfold relayouts the form while it runs, about half a second. Keep heavy widgets outside the field slots.',
    accessibility:
        'Collapsed fields leave the focus and semantics trees. Both modes are exposed as buttons with a selected state.',
    curve: MotionCurves.move,
    curveName: 'MotionCurves.move',
    keywords: ['register', 'sign up', 'segmented'],
    hint: 'Switch between the two tabs',
    knobs: const [
      RangeKnob.ms('duration', 'Duration', 520, max: 1500),
      ColorKnob('accent', 'Accent', Color(0xFF5B4FE0)),
    ],
    state: 'AuthMode _mode = AuthMode.signIn;',
    demo: (context, k) => Hold(
      AuthMode.signIn,
      (context, mode, set) => Sheet(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: AuthModeMorph(
          mode: mode,
          onModeChanged: set,
          duration: k.ms('duration'),
          accentColor: k.color('accent'),
          signUpLabel: 'Create account',
          onSubmit: () {},
          signUpLeading: const [
            PlainField('Full name', icon: Icons.person_outline_rounded),
          ],
          sharedFields: const [
            PlainField('Email', icon: Icons.alternate_email_rounded),
            PlainField(
              'Password',
              icon: Icons.lock_outline_rounded,
              obscure: true,
            ),
          ],
        ),
      ),
    ),
    code: (k) =>
        '''
AuthModeMorph(
  mode: _mode,
  onModeChanged: (mode) => setState(() => _mode = mode),
  duration: ${k.msCode('duration')},
  accentColor: ${k.colorCode('accent')},
  signUpLeading: const [
    TextField(decoration: InputDecoration(hintText: 'Full name')),
  ],
  sharedFields: const [
    TextField(decoration: InputDecoration(hintText: 'Email')),
    TextField(decoration: InputDecoration(hintText: 'Password')),
  ],
  onSubmit: () {},
)''',
    script: (s) async {
      await s.wait(500);
      await s.tap(const Offset(250, 100));
      await s.wait(1300);
      await s.tap(const Offset(110, 82));
      await s.wait(1100);
    },
  ),
  MotionEntry(
    id: 'field-focus-trace',
    name: 'Focus trace field',
    component: 'TraceField',
    file: 'trace_field',
    category: _c,
    complexity: Complexity.intermediate,
    technique: Technique.explicit,
    summary:
        'The label lifts into a notch, and the focus stroke leaves it in both directions to meet on the far side.',
    approach:
        'A CustomPainter builds the outline as one open path that begins and ends at the notch. PathMetric extracts equal lengths from both ends, so the two strokes always meet exactly opposite the label whatever the field size.',
    apis: [
      'CustomPainter',
      'PathMetric.extractPath',
      'AnimationController',
      'FocusNode',
    ],
    performance:
        'The painter listens to the controllers directly. Focusing repaints the outline without rebuilding the text field.',
    accessibility:
        'The floating label is hidden from semantics and supplied to the field itself, so it is announced once. Reduced motion switches states instantly.',
    curve: MotionCurves.move,
    curveName: 'MotionCurves.move',
    keywords: ['email', 'input', 'outline', 'floating label'],
    hint: 'Tap a field to focus it',
    knobs: const [
      RangeKnob.ms('duration', 'Trace', 620, max: 1800),
      RangeKnob('radius', 'Corner radius', 14, min: 4, max: 28, unit: ' px'),
      ColorKnob('accent', 'Accent', Color(0xFF5B4FE0)),
    ],
    demo: (context, k) => Sheet(
      padding: const EdgeInsets.fromLTRB(18, 26, 18, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (label, icon) in const [
            ('Email address', Icons.alternate_email_rounded),
            ('Workspace', Icons.work_outline_rounded),
          ]) ...[
            TraceField(
              key: ValueKey(label),
              label: label,
              prefix: Icon(icon),
              duration: k.ms('duration'),
              radius: k.number('radius'),
              accentColor: k.color('accent'),
            ),
            if (label == 'Email address') const SizedBox(height: 20),
          ],
        ],
      ),
    ),
    code: (k) =>
        '''
TraceField(
  label: 'Email address',
  prefix: const Icon(Icons.alternate_email_rounded),
  keyboardType: TextInputType.emailAddress,
  autofillHints: const [AutofillHints.email],
  duration: ${k.msCode('duration')},
  radius: ${k.numCode('radius')},
  accentColor: ${k.colorCode('accent')},
)''',
    script: (s) async {
      await s.wait(400);
      await s.tap('Email address');
      await s.wait(500);
      await s.type('Email address', 'mira@studio.dev', perKey: 60);
      await s.wait(300);
      await s.tap('Workspace');
      await s.wait(1300);
    },
  ),
  MotionEntry(
    id: 'password-visibility',
    name: 'Password reveal',
    component: 'PasswordRevealField',
    file: 'password_reveal_field',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'The eye opens and the bullets decode into letters from left to right, with an accent on the character being revealed.',
    approach:
        'A TextEditingController subclass overrides buildTextSpan and renders the first part of the text plainly and the rest as bullets. Bullets take as many code units as the glyph they hide, which keeps the caret and selection correct.',
    apis: [
      'TextEditingController.buildTextSpan',
      'AnimationController',
      'CustomPainter',
    ],
    performance:
        'Only the text spans change per frame. Passwords are short, so the span list stays tiny.',
    accessibility:
        'At rest the field is a real secure field with obscureText on, so screen readers and the platform treat it as one. The toggle has a tooltip and swaps its label.',
    keywords: ['show password', 'eye', 'visibility', 'obscure'],
    hint: 'Tap the eye',
    knobs: const [
      RangeKnob.ms('duration', 'Decode', 520, max: 1600),
      ColorKnob('accent', 'Accent', Color(0xFF5B4FE0)),
    ],
    demo: (context, k) => Keep(
      create: (_) => PasswordRevealController(text: 'c0balt-heron-91'),
      dispose: (c) => c.dispose(),
      builder: (context, controller) => Sheet(
        child: PasswordRevealField(
          controller: controller,
          duration: k.ms('duration'),
          accentColor: k.color('accent'),
        ),
      ),
    ),
    code: (k) =>
        '''
PasswordRevealField(
  hintText: 'Password',
  duration: ${k.msCode('duration')},
  accentColor: ${k.colorCode('accent')},
  onSubmitted: (password) {},
)''',
    script: (s) async {
      await s.wait(500);
      await s.tap(IconButton);
      await s.wait(1300);
      await s.tap(IconButton);
      await s.wait(1000);
    },
  ),
  MotionEntry(
    id: 'form-validation',
    name: 'Validation feedback',
    component: 'ValidationFeedback',
    file: 'validation_feedback',
    category: _c,
    complexity: Complexity.intermediate,
    technique: Technique.explicit,
    summary:
        'Wraps any input. Errors shake it and slide the reason out from underneath; success settles a green outline.',
    approach:
        'The shake is a decaying sine driven by one controller. Outline, halo and message use implicit widgets keyed on the status. An attempt counter lets the same error shake again on every submit.',
    apis: [
      'AnimationController',
      'AnimatedContainer',
      'AnimatedSize',
      'AnimatedSwitcher',
    ],
    performance:
        'The shake is a translation around a cached child. Layout only changes when the message opens or closes.',
    accessibility:
        'The message is a live region with an icon, so the result never depends on colour or movement. Reduced motion drops the shake and keeps the message.',
    keywords: ['error', 'shake', 'form', 'invalid'],
    hint: 'Press Continue twice',
    knobs: const [
      RangeKnob('amplitude', 'Shake', 10, min: 2, max: 28, unit: ' px'),
      RangeKnob.ms('duration', 'Shake length', 520, min: 200, max: 1200),
    ],
    state: '''
ValidationStatus _status = ValidationStatus.idle;
int _attempt = 0;
String? _message;''',
    demo: (context, k) => Hold<(ValidationStatus, int)>(
      (ValidationStatus.idle, 0),
      (context, state, set) => Sheet(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ValidationFeedback(
              status: state.$1,
              attempt: state.$2,
              shakeAmplitude: k.number('amplitude'),
              shakeDuration: k.ms('duration'),
              message: switch (state.$1) {
                ValidationStatus.error => 'That address is missing an @ sign',
                ValidationStatus.success => 'Looks good',
                ValidationStatus.idle => null,
              },
              child: Keep(
                create: (_) => TextEditingController(text: 'mira.studio.dev'),
                dispose: (c) => c.dispose(),
                builder: (context, controller) {
                  final fixed = state.$1 == ValidationStatus.success;
                  final text = fixed ? 'mira@studio.dev' : 'mira.studio.dev';
                  if (controller.text != text && state.$2 > 0) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => controller.text = text,
                    );
                  }
                  return TextField(
                    controller: controller,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.055),
                      contentPadding: const EdgeInsets.all(17),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: () => set((
                state.$1 == ValidationStatus.error
                    ? ValidationStatus.success
                    : ValidationStatus.error,
                state.$2 + 1,
              )),
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    ),
    code: (k) =>
        '''
ValidationFeedback(
  status: _status,
  attempt: _attempt, // increment on every submit
  message: _message,
  shakeAmplitude: ${k.numCode('amplitude')},
  shakeDuration: ${k.msCode('duration')},
  child: const TextField(),
)''',
    script: (s) async {
      await s.wait(400);
      await s.tap('Continue');
      await s.wait(1500);
      await s.tap('Continue');
      await s.wait(1200);
    },
  ),
  MotionEntry(
    id: 'password-strength',
    name: 'Password strength meter',
    component: 'PasswordStrengthMeter',
    file: 'password_strength_meter',
    category: _c,
    complexity: Complexity.simple,
    technique: Technique.implicit,
    summary:
        'Segments fill and change colour as rules are met, while the checklist ticks itself off below.',
    approach:
        'A stateless widget scores the password on every build. Each segment animates its own width factor, and later segments take slightly longer, so a pasted password sweeps across.',
    apis: ['TweenAnimationBuilder', 'AnimatedContainer', 'AnimatedSwitcher'],
    performance:
        'Rules run once per keystroke. Keep them cheap; do network checks elsewhere.',
    accessibility:
        'The bar announces its verdict as a live region, and each rule exposes a checked state.',
    curve: MotionCurves.enter,
    curveName: 'MotionCurves.enter',
    keywords: ['security', 'rules', 'signup'],
    hint: 'Type a password',
    knobs: const [
      RangeKnob.ms('duration', 'Fill', 420, max: 1200),
      RangeKnob('height', 'Bar height', 6, min: 3, max: 14, unit: ' px'),
      SwitchKnob('rules', 'Show checklist', initial: true),
    ],
    state: "String _password = '';",
    demo: (context, k) => Hold(
      '',
      (context, password, set) => Sheet(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('password'),
              onChanged: set,
              decoration: InputDecoration(
                hintText: 'New password',
                filled: true,
                fillColor: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.055),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            PasswordStrengthMeter(
              password: password,
              duration: k.ms('duration'),
              barHeight: k.number('height'),
              showRules: k.flag('rules'),
            ),
          ],
        ),
      ),
    ),
    code: (k) =>
        '''
Column(
  children: [
    TextField(onChanged: (text) => setState(() => _password = text)),
    PasswordStrengthMeter(
      password: _password,
      duration: ${k.msCode('duration')},
      barHeight: ${k.numCode('height')},
      showRules: ${k.flag('rules')},
    ),
  ],
)''',
    script: (s) async {
      await s.wait(300);
      await s.type('password', 'Heron7!blue', perKey: 190);
      await s.wait(1000);
    },
  ),
  MotionEntry(
    id: 'otp-input',
    name: 'One-time code input',
    component: 'OtpInput',
    file: 'otp_input',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'Digits spring into cells, a correct code sends a wave down the row, and a wrong one shakes it.',
    approach:
        'A transparent TextField covers the cells and handles all input. The cells are a pure rendering of its text. A second controller plays the result: a phase-shifted hop for success, a decaying sine for failure.',
    apis: [
      'AnimationController',
      'TextField',
      'AnimatedContainer',
      'SpringSimulation',
    ],
    performance:
        'Springs run only in the cell that changed. The caret controller stops as soon as the field loses focus.',
    accessibility:
        'Assistive technology sees one labelled field, not six. Paste and SMS autofill work because the input is a real text field.',
    keywords: ['verification', 'pin', 'sms', '2fa', 'code'],
    hint: 'Tap and type any six digits. 424242 is accepted',
    knobs: const [
      RangeKnob('radius', 'Corner radius', 14, min: 4, max: 26, unit: ' px'),
      RangeKnob('gap', 'Gap', 8, min: 4, max: 12, unit: ' px'),
      ColorKnob('accent', 'Accent', Color(0xFF5B4FE0)),
    ],
    state: 'OtpStatus _status = OtpStatus.idle;',
    demo: (context, k) => Hold(
      OtpStatus.idle,
      (context, status, set) => Sheet(
        padding: const EdgeInsets.fromLTRB(18, 24, 18, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter your code',
              style: TextStyle(
                fontSize: 22,
                letterSpacing: -0.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 18),
            OtpInput(
              key: const ValueKey('otp'),
              status: status,
              radius: k.number('radius'),
              gap: k.number('gap'),
              accentColor: k.color('accent'),
              onChanged: (code) {
                if (code.length < 6) set(OtpStatus.idle);
              },
              onCompleted: (code) =>
                  set(code == '424242' ? OtpStatus.success : OtpStatus.error),
            ),
          ],
        ),
      ),
    ),
    code: (k) =>
        '''
OtpInput(
  length: 6,
  status: _status,
  radius: ${k.numCode('radius')},
  gap: ${k.numCode('gap')},
  accentColor: ${k.colorCode('accent')},
  onChanged: (_) => setState(() => _status = OtpStatus.idle),
  onCompleted: (code) async {
    final valid = code == '424242'; // ask your server
    setState(() => _status = valid ? OtpStatus.success : OtpStatus.error);
  },
)''',
    script: (s) async {
      await s.wait(300);
      await s.tap('otp');
      await s.wait(300);
      await s.type('otp', '424242', perKey: 240);
      await s.wait(1500);
    },
  ),
  MotionEntry(
    id: 'verification-indicator',
    name: 'Verification indicator',
    component: 'VerificationIndicator',
    file: 'verification_indicator',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'A spinner that becomes its own answer: the arc closes, the ring fills like an iris, and the mark is drawn.',
    approach:
        'When the phase resolves, the spin controller stops where it is and a second controller extends that same arc to a full ring. Fill, mark and burst are overlapping intervals of one timeline, so there is no visible hand-off.',
    apis: ['CustomPainter', 'AnimationController', 'PathMetric', 'Interval'],
    performance:
        'Everything is painted in one CustomPaint behind a RepaintBoundary. The spin ticker stops when the result arrives.',
    accessibility:
        'A live region announces verifying, verified or failed. Success and failure differ in shape as well as colour.',
    keywords: ['spinner', 'success', 'failure', 'check'],
    hint: 'Pick an outcome',
    knobs: const [
      RangeKnob('size', 'Size', 120, min: 56, max: 180, unit: ' px'),
      RangeKnob('stroke', 'Stroke', 7, min: 3, max: 14, unit: ' px'),
      RangeKnob.ms('duration', 'Resolve', 900, min: 400, max: 2400),
    ],
    state: 'VerificationPhase _phase = VerificationPhase.loading;',
    demo: (context, k) => Hold(
      VerificationPhase.loading,
      (context, phase, set) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 210,
            child: Center(
              child: VerificationIndicator(
                phase: phase,
                size: k.number('size'),
                strokeWidth: k.number('stroke'),
                duration: k.ms('duration'),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final (p, label) in const [
                (VerificationPhase.loading, 'Check'),
                (VerificationPhase.success, 'Accept'),
                (VerificationPhase.failure, 'Reject'),
              ])
                FilledButton.tonal(onPressed: () => set(p), child: Text(label)),
            ],
          ),
        ],
      ),
    ),
    code: (k) =>
        '''
VerificationIndicator(
  phase: _phase,
  size: ${k.numCode('size')},
  strokeWidth: ${k.numCode('stroke')},
  duration: ${k.msCode('duration')},
  onResolved: () => Navigator.of(context).maybePop(),
)''',
    script: (s) async {
      await s.wait(1000);
      await s.tap('Accept');
      await s.wait(1500);
      await s.tap('Check');
      await s.wait(700);
      await s.tap('Reject');
      await s.wait(1300);
    },
  ),
  MotionEntry(
    id: 'social-login',
    name: 'Social login row',
    component: 'SocialLoginRow',
    file: 'social_login_row',
    category: _c,
    complexity: Complexity.intermediate,
    technique: Technique.implicit,
    summary:
        'The provider you tap grows to claim the whole row and states what is happening. The others step aside.',
    approach:
        'Buttons are AnimatedPositioned inside a Stack, with positions computed from the selected index. The chosen button is painted last so it can sweep over its neighbours, and its label fades in once there is room.',
    apis: [
      'AnimatedPositioned',
      'AnimatedContainer',
      'AnimatedSize',
      'LayoutBuilder',
    ],
    performance:
        'Three or four implicitly animated boxes. Nothing runs while the row is at rest.',
    accessibility:
        'Each button is announced by provider name. Hidden providers stop accepting taps. Tapping the open pill cancels.',
    curve: MotionCurves.move,
    curveName: 'MotionCurves.move',
    keywords: ['oauth', 'provider', 'google', 'apple'],
    hint: 'Tap a provider, then tap again to cancel',
    knobs: const [
      RangeKnob.ms('duration', 'Duration', 520, max: 1500),
      RangeKnob('radius', 'Corner radius', 16, min: 4, max: 28, unit: ' px'),
    ],
    state: 'int? _provider;',
    demo: (context, k) => Hold<int?>(
      null,
      (context, selected, set) => Sheet(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Continue with',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            SocialLoginRow(
              duration: k.ms('duration'),
              radius: k.number('radius'),
              selected: selected,
              onSelected: set,
              providers: const [
                SocialProvider(
                  name: 'Apple',
                  icon: Icon(Icons.apple_rounded),
                  color: Color(0xFF14171F),
                ),
                SocialProvider(
                  name: 'Facebook',
                  icon: Icon(Icons.facebook_rounded),
                  color: Color(0xFF1B6FE4),
                ),
                SocialProvider(
                  name: 'Discord',
                  icon: Icon(Icons.discord_rounded),
                  color: Color(0xFF5561E8),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
    code: (k) =>
        '''
SocialLoginRow(
  selected: _provider,
  onSelected: (index) => setState(() => _provider = index),
  duration: ${k.msCode('duration')},
  radius: ${k.numCode('radius')},
  providers: const [
    SocialProvider(
      name: 'Apple',
      icon: Icon(Icons.apple_rounded),
      color: Color(0xFF14171F),
    ),
    SocialProvider(
      name: 'Facebook',
      icon: Icon(Icons.facebook_rounded),
      color: Color(0xFF1B6FE4),
    ),
  ],
)''',
    script: (s) async {
      await s.wait(400);
      await s.tap(Icons.facebook_rounded);
      await s.wait(1300);
      await s.tap(Icons.facebook_rounded);
      await s.wait(1000);
    },
  ),
  MotionEntry(
    id: 'forgot-password-envelope',
    name: 'Envelope send',
    component: 'EnvelopeSend',
    file: 'envelope_send',
    category: _c,
    complexity: Complexity.advanced,
    technique: Technique.explicit,
    summary:
        'A reset form folds into an envelope, the flap closes, and it flies off to make room for the confirmation.',
    approach:
        'One controller, seven intervals: fold, appear, close, crouch, fly, clear, arrive. The crouch before take-off is what gives the envelope weight. The envelope itself is drawn, so it takes your brand colour.',
    apis: ['AnimationController', 'Interval', 'CustomPainter', 'Transform'],
    performance:
        'The form is scaled, not resized, so it never relayouts mid-flight. Opacity layers exist only while they are partly transparent.',
    accessibility:
        'Reduced motion swaps straight to the confirmation, which is a live region either way. The form leaves the focus tree as soon as it is sent.',
    keywords: ['forgot password', 'magic link', 'email', 'reset'],
    hint: 'Send the link',
    knobs: const [
      RangeKnob.ms('duration', 'Sequence', 2100, min: 900, max: 4000),
      ColorKnob('envelope', 'Envelope', Color(0xFF5B4FE0)),
    ],
    state: 'bool _sent = false;',
    demo: (context, k) => Hold(
      false,
      (context, sent, set) => EnvelopeSend(
        key: ValueKey(k.ms('duration')),
        sent: sent,
        duration: k.ms('duration'),
        envelopeColor: k.color('envelope'),
        form: Sheet(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Forgot your password?',
                style: TextStyle(
                  fontSize: 21,
                  letterSpacing: -0.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              const Text('We will email you a link to set a new one.'),
              const SizedBox(height: 16),
              const PlainField('Email', icon: Icons.alternate_email_rounded),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => set(true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
                child: const Text('Send link'),
              ),
            ],
          ),
        ),
        confirmation: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Check your inbox',
              style: TextStyle(
                fontSize: 26,
                letterSpacing: -0.7,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            const Text('The link works for 15 minutes.'),
            const SizedBox(height: 14),
            TextButton(
              onPressed: () => set(false),
              child: const Text('Use a different address'),
            ),
          ],
        ),
      ),
    ),
    code: (k) =>
        '''
EnvelopeSend(
  sent: _sent,
  duration: ${k.msCode('duration')},
  envelopeColor: ${k.colorCode('envelope')},
  form: FilledButton(
    onPressed: () => setState(() => _sent = true),
    child: const Text('Send link'),
  ),
  confirmation: const Text('Check your inbox'),
)''',
    script: (s) async {
      await s.wait(500);
      await s.tap('Send link');
      await s.wait(3000);
    },
  ),
  MotionEntry(
    id: 'onboarding-parallax',
    name: 'Onboarding parallax',
    component: 'OnboardingPager',
    file: 'onboarding_pager',
    category: _c,
    complexity: Complexity.intermediate,
    technique: Technique.explicit,
    summary:
        'Illustrations come apart in depth as you swipe, while background, dots and copy blend between pages.',
    approach:
        'Everything is a function of PageController.page. Each layer multiplies the page offset by its own depth, so the illustration separates under the finger and reassembles when the page lands.',
    apis: [
      'PageController',
      'AnimatedBuilder',
      'Transform.translate',
      'Color.lerp',
    ],
    performance:
        'Only the visible pages listen to the controller. Give complex artwork a RepaintBoundary before passing it as a layer.',
    accessibility:
        'Reduced motion removes the parallax and spin and jumps between pages from the button. The copy is ordinary text in reading order.',
    keywords: ['intro', 'walkthrough', 'illustration', 'pager'],
    hint: 'Swipe sideways or press Next',
    fullBleed: true,
    knobs: const [
      RangeKnob.ms('duration', 'Page duration', 700, min: 300, max: 1600),
      RangeKnob('depth', 'Depth', 1, min: 0, max: 2, decimals: 1),
    ],
    demo: (context, k) => OnboardingPager(
      pageDuration: k.ms('duration'),
      steps: [
        for (final (title, body, color, a, b, icon) in const [
          (
            'Find your people',
            'Join rooms that match what you are making this week.',
            Color(0xFFFFD9A8),
            Color(0xFFF0442E),
            Color(0xFF5B4FE0),
            Icons.people_alt_rounded,
          ),
          (
            'Share the messy part',
            'Post drafts early. Feedback lands while it still helps.',
            Color(0xFFC6E7DD),
            Color(0xFF0C7A69),
            Color(0xFFFFB02E),
            Icons.brush_rounded,
          ),
          (
            'Ship it together',
            'Set a date, bring a friend, and press the button.',
            Color(0xFFDAD5FF),
            Color(0xFF5B4FE0),
            Color(0xFFF0442E),
            Icons.rocket_launch_rounded,
          ),
        ])
          OnboardingStep(
            title: title,
            body: body,
            color: color,
            layers: [
              OnboardingLayer(
                depth: 0.15 * k.number('depth'),
                child: Container(
                  width: 168,
                  height: 168,
                  decoration: BoxDecoration(color: a, shape: BoxShape.circle),
                ),
              ),
              OnboardingLayer(
                depth: 0.6 * k.number('depth'),
                spin: 1.6,
                alignment: const Alignment(0.72, -0.75),
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: b,
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
              OnboardingLayer(
                depth: 0.9 * k.number('depth'),
                alignment: const Alignment(-0.78, 0.72),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              OnboardingLayer(
                depth: 0.35 * k.number('depth'),
                spin: 0.4,
                child: Icon(icon, size: 82, color: Colors.white),
              ),
            ],
          ),
      ],
    ),
    code: (k) =>
        '''
OnboardingPager(
  pageDuration: ${k.msCode('duration')},
  onFinished: () {},
  steps: const [
    OnboardingStep(
      title: 'Find your people',
      body: 'Join rooms that match what you are making this week.',
      color: Color(0xFFFFD9A8),
      layers: [
        OnboardingLayer(depth: ${(0.15 * k.number('depth')).toStringAsFixed(2)}, child: CircleAvatar(radius: 84)),
        OnboardingLayer(depth: ${(0.6 * k.number('depth')).toStringAsFixed(2)}, spin: 1.6, child: Icon(Icons.star)),
      ],
    ),
    OnboardingStep(
      title: 'Share the messy part',
      body: 'Post drafts early.',
      color: Color(0xFFC6E7DD),
      layers: [OnboardingLayer(child: Icon(Icons.brush_rounded, size: 82))],
    ),
  ],
)''',
    script: (s) async {
      await s.wait(500);
      await s.drag(const Offset(310, 150), const Offset(-250, 0), ms: 900);
      await s.wait(900);
      await s.tap('Next');
      await s.wait(1300);
    },
  ),
  MotionEntry(
    id: 'aurora-background',
    name: 'Aurora background',
    component: 'AuroraBackground',
    file: 'aurora_background',
    category: _c,
    complexity: Complexity.simple,
    technique: Technique.explicit,
    summary:
        'Soft coloured lights drift behind a sign-in screen in a loop with no visible seam.',
    approach:
        'Each colour is a radial gradient whose centre follows a closed Lissajous path. Whole-number frequencies guarantee that the last frame equals the first.',
    apis: ['CustomPainter', 'RadialGradient', 'AnimationController.repeat'],
    performance:
        'Gradients only, with no blur filter, so cost scales with area and not with a kernel. It sits behind its own RepaintBoundary.',
    accessibility:
        'Reduced motion freezes the field at a composed frame. Check text contrast against your lightest light colour.',
    loops: true,
    fullBleed: true,
    keywords: ['gradient', 'mesh', 'backdrop'],
    knobs: const [
      RangeKnob.ms('period', 'Loop', 14000, min: 4000, max: 30000),
      RangeKnob('intensity', 'Intensity', 0.85, min: 0.2, max: 1, decimals: 2),
    ],
    demo: (context, k) => AuroraBackground(
      period: k.ms('period'),
      intensity: k.number('intensity'),
      child: const Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: EdgeInsets.all(26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Late nights,\ngood company.',
                style: TextStyle(
                  fontSize: 36,
                  height: 1.05,
                  letterSpacing: -1.2,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 10),
              Text(
                'Sign in to join the room.',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    ),
    code: (k) =>
        '''
AuroraBackground(
  period: ${k.msCode('period')},
  intensity: ${k.numCode('intensity', 2)},
  colors: const [
    Color(0xFFFF7A59),
    Color(0xFFFFC46B),
    Color(0xFF5AA9E6),
    Color(0xFF7D6BF2),
  ],
  child: const Center(child: Text('Sign in')),
)''',
    script: (s) => s.wait(3400),
  ),
];
