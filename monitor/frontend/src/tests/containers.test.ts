import { get } from 'svelte/store'
import { describe, it, expect, vi, beforeEach } from 'vitest'
import { render, screen, fireEvent, waitFor } from '@testing-library/svelte'
import '@testing-library/jest-dom/vitest'
import Containers from '../desk/apps/containers/ContainersApp.svelte'
import { LL } from '../i18n/i18n-svelte'
import { ApiError, api } from '../lib/api'
import { capabilitiesStore } from '../lib/capabilities.svelte'
import { servers } from '../lib/servers.svelte'
import type { Capabilities, ContainerImage, ContainerRow, ContainerView } from '../types'

vi.mock('../lib/api', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../lib/api')>()),
  api: { getContainers: vi.fn(), actContainer: vi.fn() },
}))
const ll = get(LL)
const getContainers = vi.mocked(api.getContainers)
const actContainer = vi.mocked(api.actContainer)

const view = (): ContainerView =>
  ({
    part: 'containers',
    available: true,
    reason_kind: null,
    reason: null,
    runtime: { kind: 'docker', version: '27.0' },
    containers: [],
    images: [],
    unused_tagged: null,
    usage: null,
    logs: null,
  }) as unknown as ContainerView

const IMAGE: ContainerImage = {
  repository: 'alpine',
  tag: 'latest',
  id: 'sha256:abc',
  digest: null,
  size: '8MB',
  containers: 0,
  created_at: null,
  created: null,
  dangling: false,
  reference: 'alpine:latest',
}

/// A running container, which is the only state a shell is offered in.
const RUNNING: ContainerRow = {
  id: 'abc',
  name: 'web',
  image: 'nginx:alpine',
  project: null,
  working_dir: null,
  ports: null,
  raw_status: 'Up 2 hours',
  status: 'running',
  stats: null,
  actions: ['stop', 'restart', 'remove', 'logs', 'terminal'],
}

describe('Containers page', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    getContainers.mockResolvedValue(view())
    actContainer.mockResolvedValue({ ...view(), exit_code: 0, output: '' } as never)
  })

  it('asks before pruning volumes, and prunes only on the answer', async () => {
    render(Containers)
    await fireEvent.click(await screen.findByRole('button', { name: ll.containerPruneVolumes() }))
    expect(actContainer).not.toHaveBeenCalled()
    expect(await screen.findByText(ll.containerPruneVolumesConfirm())).toBeInTheDocument()

    await fireEvent.click(screen.getByRole('button', { name: ll.cancel() }))
    expect(actContainer).not.toHaveBeenCalled()

    await fireEvent.click(screen.getByRole('button', { name: ll.containerPruneVolumes() }))
    const buttons = await screen.findAllByRole('button', { name: ll.containerPruneVolumes() })
    await fireEvent.click(buttons.at(-1)!)
    await waitFor(() => expect(actContainer).toHaveBeenCalledWith({ action: 'prune_volumes' }))
  })

  /// Confirms a volume prune, the simplest action to drive from the page.
  async function pruneVolumes() {
    render(Containers)
    await fireEvent.click(await screen.findByRole('button', { name: ll.containerPruneVolumes() }))
    const buttons = await screen.findAllByRole('button', { name: ll.containerPruneVolumes() })
    await fireEvent.click(buttons.at(-1)!)
  }

  it('says an action failed even when the runtime printed nothing', async () => {
    actContainer.mockResolvedValue({ ...view(), exit_code: 1, output: null } as never)
    await pruneVolumes()
    expect(await screen.findByText(ll.containerActionFailed({ code: 1 }))).toBeInTheDocument()
  })

  it('says an action did not finish when the answer has no exit code', async () => {
    actContainer.mockResolvedValue(view() as never)
    await pruneVolumes()
    expect(await screen.findByText(ll.containerActionUnfinished())).toBeInTheDocument()
  })

  it('says nothing about a quiet success', async () => {
    await pruneVolumes()
    await waitFor(() => expect(actContainer).toHaveBeenCalled())
    expect(screen.queryByText(ll.containerActionFailed({ code: 0 }))).not.toBeInTheDocument()
    expect(screen.queryByText(ll.containerActionUnfinished())).not.toBeInTheDocument()
  })
})

describe('Containers page on the images tab', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    getContainers.mockImplementation(async (part) =>
      part === 'images'
        ? ({
            ...view(),
            part: 'images',
            images: [IMAGE],
          } as unknown as ContainerView)
        : view(),
    )
    // What the agent answers to any change: the container listing only.
    actContainer.mockResolvedValue({ ...view(), exit_code: 0, output: '' } as never)
  })

  it('reads the images again when a change answers the other listing', async () => {
    render(Containers)
    await fireEvent.click(await screen.findByRole('button', { name: ll.containerImages() }))
    expect(await screen.findByText(/alpine/)).toBeInTheDocument()

    // `system prune` answers the container listing, so this tab is stale and
    // has to be read again rather than replaced with a listing it does not show.
    await fireEvent.click(screen.getByRole('button', { name: ll.containerPruneSystem() }))
    const buttons = await screen.findAllByRole('button', { name: ll.containerPruneSystem() })
    await fireEvent.click(buttons.at(-1)!)

    await waitFor(() =>
      expect(actContainer).toHaveBeenCalledWith({
        action: 'prune_system',
        all_unused_images: false,
        include_volumes: false,
      }),
    )
    await waitFor(() => expect(getContainers.mock.calls.filter(([part]) => part === 'images').length).toBe(2))
    expect(await screen.findByText(/alpine/)).toBeInTheDocument()
  })

  it('asks before removing an image, and sends the tag on the row', async () => {
    render(Containers)
    await fireEvent.click(await screen.findByRole('button', { name: ll.containerImages() }))
    // Select the image; its actions sit over the status bar.
    await fireEvent.click(await screen.findByText(/alpine/))

    await fireEvent.click(screen.getByRole('button', { name: ll.containerRemove() }))
    expect(actContainer).not.toHaveBeenCalled()
    expect(await screen.findByText(ll.containerRemoveImageConfirm({ name: 'alpine:latest' }))).toBeInTheDocument()

    const buttons = await screen.findAllByRole('button', { name: ll.containerRemove() })
    await fireEvent.click(buttons.at(-1)!)
    await waitFor(() =>
      expect(actContainer).toHaveBeenCalledWith({ action: 'remove_image', id: 'alpine:latest' }),
    )
  })

  it('removes an image with no name by its id', async () => {
    getContainers.mockImplementation(async (part) =>
      part === 'images'
        ? ({
            ...view(),
            part: 'images',
            images: [{ ...IMAGE, repository: '<none>', tag: '<none>', dangling: true, reference: 'abc' }],
          } as unknown as ContainerView)
        : view(),
    )
    render(Containers)
    await fireEvent.click(await screen.findByRole('button', { name: ll.containerImages() }))
    await fireEvent.click((await screen.findAllByText(/<none>/))[0])
    await fireEvent.click(screen.getByRole('button', { name: ll.containerRemove() }))
    const buttons = await screen.findAllByRole('button', { name: ll.containerRemove() })
    await fireEvent.click(buttons.at(-1)!)
    await waitFor(() =>
      expect(actContainer).toHaveBeenCalledWith({ action: 'remove_image', id: 'sha256:abc' }),
    )
  })

  it('sends the prune scope from the checkbox', async () => {
    render(Containers)
    await fireEvent.click(await screen.findByRole('button', { name: ll.containerImages() }))
    await screen.findByText(/alpine/)

    await fireEvent.click(screen.getByRole('button', { name: ll.containerPruneImages() }))
    await fireEvent.click(screen.getByRole('checkbox'))
    const buttons = await screen.findAllByRole('button', { name: ll.containerPruneImages() })
    await fireEvent.click(buttons.at(-1)!)

    await waitFor(() =>
      expect(actContainer).toHaveBeenCalledWith({ action: 'prune_images', all_unused: true }),
    )
  })

  it('shows a refusal code translated', async () => {
    actContainer.mockRejectedValueOnce(
      new ApiError('invalid_input', 400, undefined, {
        error: 'invalid_input',
        issue: 'invalid_reference',
      }),
    )
    render(Containers)
    await fireEvent.click(await screen.findByRole('button', { name: ll.containerImages() }))
    await fireEvent.click(await screen.findByText(/alpine/))

    await fireEvent.click(screen.getByRole('button', { name: ll.containerRemove() }))
    const buttons = await screen.findAllByRole('button', { name: ll.containerRemove() })
    await fireEvent.click(buttons.at(-1)!)

    expect(await screen.findByText(ll.containerErrInvalidReference())).toBeInTheDocument()
  })

  it('says no runtime answered when the action found none', async () => {
    actContainer.mockRejectedValueOnce(
      new ApiError('no_runtime', 409, undefined, { error: 'no_runtime', issue: 'no_runtime' }),
    )
    render(Containers)
    await fireEvent.click(await screen.findByRole('button', { name: ll.containerImages() }))
    await fireEvent.click(await screen.findByText(/alpine/))

    await fireEvent.click(screen.getByRole('button', { name: ll.containerRemove() }))
    const buttons = await screen.findAllByRole('button', { name: ll.containerRemove() })
    await fireEvent.click(buttons.at(-1)!)

    expect(await screen.findByText(ll.containerActionNoRuntime())).toBeInTheDocument()
  })

  it('drops an answer that arrives after the server changed', async () => {
    servers.list = [{ id: 'local', url: '', token: 't' }]
    servers.currentId = 'local'
    let answer: (v: Awaited<ReturnType<typeof api.actContainer>>) => void = () => {}
    actContainer.mockReturnValueOnce(new Promise((resolve) => (answer = resolve)))

    render(Containers)
    await fireEvent.click(await screen.findByRole('button', { name: ll.containerImages() }))
    await screen.findByText(/alpine/)
    await fireEvent.click(screen.getByRole('button', { name: ll.containerPruneImages() }))
    const buttons = await screen.findAllByRole('button', { name: ll.containerPruneImages() })
    await fireEvent.click(buttons.at(-1)!)
    await waitFor(() => expect(actContainer).toHaveBeenCalled())

    // A pull may take minutes; the sidebar can move on in between.
    servers.add('https://another.example')
    answer({
      ...view(),
      part: 'images',
      images: [{ ...IMAGE, repository: 'redis-marker' }],
      exit_code: 0,
      output: '',
    } as never)
    await new Promise((r) => setTimeout(r, 50))

    expect(screen.queryByText(/redis-marker/)).toBeNull()
  })
})

describe('Containers page shell action', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    servers.list = [{ id: 'local', url: '', token: 't' }]
    servers.currentId = 'local'
    getContainers.mockResolvedValue({ ...view(), containers: [RUNNING] } as unknown as ContainerView)
    actContainer.mockResolvedValue({ ...view(), containers: [RUNNING], exit_code: 0, output: '' } as never)
  })

  it('is hidden when the agent does not list container_exec', async () => {
    capabilitiesStore.byServer['local'] = {
      features: ['containers'],
      access: { ok: true },
    } as unknown as Capabilities
    render(Containers)
    await fireEvent.click(await screen.findByText('web'))
    expect(screen.queryByRole('button', { name: ll.containerOpenShell() })).toBeNull()
  })

  it('is offered for a running container when the agent and the account allow it', async () => {
    capabilitiesStore.byServer['local'] = {
      features: ['containers', 'container_exec'],
      access: { ok: true },
    } as unknown as Capabilities
    render(Containers)
    // A container's actions are the selected one's.
    await fireEvent.click(await screen.findByText('web'))
    expect(await screen.findByRole('button', { name: ll.containerOpenShell() })).toBeInTheDocument()
  })
})
