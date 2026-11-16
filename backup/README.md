# 历史版本备份

主工程是上一级的 [铁颚洞穴关卡制](../project.godot)。日常开发和出包使用主工程。

| 版本 | 本地路径 | 启动方式 |
| --- | --- | --- |
| 2026-11-12 计时洞穴虫潮 · 旧界面与操控 | `releases/cave-swarm-classic-ui-20261112/` | 双击其中的 `RunBuildPew.exe`。同目录的运行库、许可和图标随包保存。 |
| 2026-11-13 计时模式源码快照 | `timed-swarm-source-20261113/` | 用 Godot 4.6.3 导入其中的 `project.godot`，按 F5。 |
| 2026-11-07 原远征版 | `legacy-expeditions-20261107/` | 用 Godot 4.6.3 导入其中的 `project.godot`，按 F5。旧 Windows 包的构建记录在 `releases/Centipede-Windows/`。 |
| 2026-11-05 旧 Web 试玩 | `releases/centipede-web-20261105/` | 通过本地 HTTP 静态服务器提供其中的 `index.html`。 |
| 2026-11-07 性能对照源码 | `performance-baseline-20261107/` | 历史性能对照使用的源码快照。 |
| 早期虫潮构筑 | `releases/rogue-core-20261110/`、`releases/cave-swarm-20261112/` | 保留构建记录、校验清单及附带文件。 |

原远征源码按 11 月 7 日构建清单的 SHA-256 恢复，资源取自现有工程。目录内的 `SOURCE.md` 记录如何还原构建和存档位置。计时虫潮的 11 月 12 日归档以当时发布的完整可玩包为准。

备份文件保存在本机，Godot 主工程扫描和 Git 均跳过其中的包及工程副本。
