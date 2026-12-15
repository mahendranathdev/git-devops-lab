# Git and GitHub for DevOps

Study independently or [open the interactive replay](https://devops-sprint-mp-2714.yellowdrift128.chatgpt.site/git.html). The replay is also available offline by opening web/git.html.

- [31 timestamped video notes](VIDEO.md) for [the course](https://youtu.be/mAFoROnOfHs)
- [Command reference with 167 examples](COMMANDS.md)
- [20 interview answers](INTERVIEW.md)
- [Two practical labs](LABS.md)

Use Linux, Bash, Git 2.28+ and standard Linux utilities. Run the labs as a normal user. They create fresh temporary repositories and do not push to any remote. Do not commit terminal output containing host or filesystem details.

If you downloaded the ZIP, extract it for reading. To preserve the original commit history, download the bundle instead and run:

```bash
git clone git-devops-lab.bundle git-devops-lab
cd git-devops-lab
git log --oneline
```

GitHub publishing is optional. From the cloned practice repository, after signing in with gh, use these commands only if the remote named origin points to the downloaded bundle and the new repository name is available.

```bash
git remote -v
git remote rename origin offline
gh repo create git-devops-lab --private --source=. --remote=origin --push
```
