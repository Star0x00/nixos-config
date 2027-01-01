{
  config,
  username,
  pkgs,
  ...
}:

let
  vault = "${config.users.users.${username}.home}/Documents/study-vault";
  model = "minimax-cn/DeepSeek-Flash:high";
in
{
  systemd.user.services.study-review-quiz = {
    description = "Generate due review quizzes from study-vault with pi";
    path = with pkgs; [
      pi-coding-agent
      nodejs-slim
      bash
      coreutils
      gnugrep
      git
    ];
    serviceConfig = {
      Type = "oneshot";
      WorkingDirectory = vault;
      EnvironmentFile = config.sops.templates."llm.env".path;
      TimeoutStartSec = "15min";
    };
    script = ''
      set -eu
      cd ${vault}

      if ./scripts/due.sh | grep -q '^No sections due'; then
        exit 0
      fi

      today=$(date +%F)
      if [ -f "tests/review/$today.md" ]; then
        exit 0
      fi

      pi --print --no-session --model ${model} "先读取 .pi/skills/study/SKILL.md，按 review 子命令执行：根据 ./scripts/due.sh 的到期节生成 tests/review/''${today}.md，最后运行 node scripts/dashboard.mjs 刷新首页"
    '';
  };

  systemd.user.timers.study-review-quiz = {
    description = "Daily due review quiz generation";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 20:30:00";
      Persistent = true;
      RandomizedDelaySec = "15min";
    };
  };
}
